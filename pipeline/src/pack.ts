// Builds versioned content packs from the authored content/ folder (docs/07-content-pipeline.md, Step 4).
//
// One pack per unit holds the unit, its lessons, and its exercises. A manifest lists every pack with its
// version, item count, and SHA-256 checksum (the same fields as the `content_packs` table in
// docs/12-data-models.md). The iOS app reads the bundled manifest and packs through ContentStore.
import { createHash } from "node:crypto";
import { existsSync } from "node:fs";
import { mkdir, readdir, readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { ExerciseEnvelopeSchema, ExerciseSchema, TeachCardSchema } from "./schemas.ts";

/** Bump when the pack or manifest shape changes in a way older apps can't read. */
export const PACK_FORMAT_VERSION = 1;
export const MANIFEST_FILE = "content-manifest.json";

export function packFileName(unitId: string): string {
  return `pack-${unitId}.json`;
}

type JSONObject = Record<string, unknown>;

export interface ContentPack {
  formatVersion: number;
  unitId: string;
  version: number;
  tracks: JSONObject[];
  units: JSONObject[];
  lessons: JSONObject[];
  exercises: JSONObject[];
}

export interface ManifestEntry {
  unitId: string;
  version: number;
  /** Pack file path, relative to the manifest. */
  path: string;
  /** Lowercase hex SHA-256 of the pack file bytes. */
  checksum: string;
  /** Number of exercise items in the pack. */
  itemCount: number;
  publishedAt: string;
}

export interface ContentManifest {
  formatVersion: number;
  packs: ManifestEntry[];
  /** Item ids pulled after shipping (docs/17-operations.md, bad content). The app drops them. */
  retiredItemIds: string[];
}

export interface AuthoredContent {
  units: Map<string, JSONObject>;
  lessons: JSONObject[];
  exercises: JSONObject[];
}

async function jsonFiles(dir: string): Promise<string[]> {
  if (!existsSync(dir)) return [];
  const entries = await readdir(dir, { recursive: true, withFileTypes: true });
  return entries
    .filter((e) => e.isFile() && e.name.endsWith(".json"))
    .map((e) => path.join(e.parentPath, e.name))
    .sort();
}

async function readObject(file: string): Promise<JSONObject> {
  const value: unknown = JSON.parse(await readFile(file, "utf8"));
  if (typeof value !== "object" || value === null || Array.isArray(value)) {
    throw new Error(`${file}: expected a JSON object`);
  }
  return value as JSONObject;
}

function requireString(obj: JSONObject, key: string, file: string): string {
  const v = obj[key];
  if (typeof v !== "string" || v.length === 0) throw new Error(`${file}: "${key}" must be a non-empty string`);
  return v;
}

/** Reads content/units, content/lessons, and content/exercises. Throws on the first invalid file. */
export async function readAuthoredContent(contentDir: string): Promise<AuthoredContent> {
  const units = new Map<string, JSONObject>();
  for (const file of await jsonFiles(path.join(contentDir, "units"))) {
    const unit = await readObject(file);
    const id = requireString(unit, "id", file);
    if (units.has(id)) throw new Error(`${file}: duplicate unit id "${id}"`);
    units.set(id, unit);
  }
  const lessons: JSONObject[] = [];
  for (const file of await jsonFiles(path.join(contentDir, "lessons"))) {
    const lesson = await readObject(file);
    requireString(lesson, "id", file);
    requireString(lesson, "unitId", file);
    if (!Array.isArray(lesson.exercises)) throw new Error(`${file}: "exercises" must be an array`);
    lessons.push(lesson);
  }
  const exercises: JSONObject[] = [];
  for (const file of await jsonFiles(path.join(contentDir, "exercises"))) {
    const exercise = await readObject(file);
    if (exercise.type === "teachCard") {
      // Teach cards share the folder but not the graded envelope (no explanation or difficulty).
      const card = TeachCardSchema.safeParse(exercise);
      if (!card.success) throw new Error(`${file}: ${card.error.message}`);
      exercises.push(exercise);
      continue;
    }
    const envelope = ExerciseEnvelopeSchema.safeParse(exercise);
    if (!envelope.success) throw new Error(`${file}: ${envelope.error.message}`);
    const full = ExerciseSchema.safeParse(exercise);
    if (!full.success) throw new Error(`${file}: ${full.error.message}`);
    exercises.push(exercise);
  }
  return { units, lessons, exercises };
}

const byId = (a: JSONObject, b: JSONObject) => {
  const x = String(a.id);
  const y = String(b.id);
  return x < y ? -1 : x > y ? 1 : 0;
};

/**
 * Live steps and the field that names their stored definition (docs/12-data-models.md, Lesson).
 * The backend grades against that definition; see backend/supabase/functions/_shared/live-content.ts.
 */
export const LIVE_REF_ID_FIELDS = {
  promptDuel: "goalId",
  teachItBack: "exerciseId",
  explain: "itemId",
} as const;

/**
 * Every live step needs a static fallback in the same unit (docs/06-ai-system.md, Fallbacks): the app
 * shows it offline, out of Sparks, or when the daily AI cap is reached. A lesson without one is rejected.
 */
function checkLiveRef(lessonId: string, unitId: string, ref: JSONObject, exerciseIds: Set<string>): void {
  const type = String(ref.type);
  if (!Object.hasOwn(LIVE_REF_ID_FIELDS, type)) {
    throw new Error(`Lesson ${lessonId} has a live step of unknown type "${type}"`);
  }
  const idField = LIVE_REF_ID_FIELDS[type as keyof typeof LIVE_REF_ID_FIELDS];
  if (typeof ref[idField] !== "string" || ref[idField] === "") {
    throw new Error(`Lesson ${lessonId} has a live ${type} step without "${idField}"`);
  }
  if (typeof ref.fallbackId !== "string" || ref.fallbackId === "") {
    throw new Error(`Lesson ${lessonId} has a live ${type} step without a fallbackId`);
  }
  if (!exerciseIds.has(ref.fallbackId)) {
    throw new Error(`Lesson ${lessonId} live ${type} fallback ${ref.fallbackId} is not a static exercise in unit ${unitId}`);
  }
}

/** The pack for one unit. Lessons and exercises are sorted by id so the output is stable. */
export function buildPack(content: AuthoredContent, unitId: string, version: number): ContentPack {
  const unit = content.units.get(unitId);
  if (!unit) throw new Error(`No unit "${unitId}" in content/units`);
  const lessons = content.lessons.filter((l) => l.unitId === unitId).sort(byId);
  const exercises = content.exercises.filter((e) => e.unitId === unitId).sort(byId);

  // Lessons are authored one at a time, so a unit may list lessons that don't exist yet. Every lesson
  // that does exist must be listed by its unit, and the unit's first lesson must exist (it is the one
  // the app opens first, offline).
  const listed = new Set(
    [...(Array.isArray(unit.lessonIds) ? unit.lessonIds : []), unit.checkpointLessonId, unit.bossLessonId]
      .filter((id): id is string => typeof id === "string"),
  );
  for (const lesson of lessons) {
    if (!listed.has(String(lesson.id))) {
      throw new Error(`Lesson ${String(lesson.id)} is not listed in unit ${unitId} (lessonIds, checkpointLessonId, bossLessonId)`);
    }
  }
  if (!Number.isInteger(unit.order) || (unit.order as number) < 1) {
    throw new Error(`Unit ${unitId}: order must be a whole number above 0, its place in the path`);
  }
  const firstLessonId = Array.isArray(unit.lessonIds) ? unit.lessonIds[0] : undefined;
  if (typeof firstLessonId !== "string" || !lessons.some((l) => l.id === firstLessonId)) {
    throw new Error(`Unit ${unitId}: first lesson ${String(firstLessonId)} is not in content/lessons`);
  }

  // `static` refs must point at an exercise and `teachCard` refs at a teach card, both in this unit.
  const exerciseIds = new Set(exercises.filter((e) => e.type !== "teachCard").map((e) => String(e.id)));
  const teachCardIds = new Set(exercises.filter((e) => e.type === "teachCard").map((e) => String(e.id)));
  for (const lesson of lessons) {
    for (const ref of lesson.exercises as JSONObject[]) {
      if (ref.kind === "static" && !exerciseIds.has(String(ref.id))) {
        throw new Error(`Lesson ${String(lesson.id)} references exercise ${String(ref.id)}, which is not in unit ${unitId}`);
      }
      if (ref.kind === "teachCard" && !teachCardIds.has(String(ref.id))) {
        throw new Error(`Lesson ${String(lesson.id)} references teach card ${String(ref.id)}, which is not in unit ${unitId}`);
      }
      if (ref.kind === "live") checkLiveRef(String(lesson.id), unitId, ref, exerciseIds);
    }
  }
  return { formatVersion: PACK_FORMAT_VERSION, unitId, version, tracks: [], units: [unit], lessons, exercises };
}

export function serializePack(pack: ContentPack): string {
  return JSON.stringify(pack, null, 2) + "\n";
}

export function sha256(text: string): string {
  return createHash("sha256").update(text, "utf8").digest("hex");
}

export interface BundleResult {
  manifest: ContentManifest;
  /** File name to contents, for every file the output folder must hold. */
  files: Map<string, string>;
  /** Units whose pack got a new version. */
  changed: string[];
}

/**
 * Builds a pack for every unit in content/units. A unit keeps its version (and publishedAt) when its
 * pack is unchanged; otherwise the version goes up by one.
 */
export function bundle(content: AuthoredContent, previous: ContentManifest | undefined, now: Date): BundleResult {
  const files = new Map<string, string>();
  const packs: ManifestEntry[] = [];
  const changed: string[] = [];
  // Anything whose unitId has no unit file would end up in no pack, so fail loudly instead.
  for (const item of [...content.lessons, ...content.exercises]) {
    if (!content.units.has(String(item.unitId))) {
      throw new Error(`${String(item.id)} has unitId "${String(item.unitId)}", which is not in content/units`);
    }
  }
  const places = new Map<unknown, string>();
  for (const [unitId, unit] of content.units) {
    const taken = places.get(unit.order);
    if (taken) throw new Error(`Units ${taken} and ${unitId} have the same order ${String(unit.order)}`);
    places.set(unit.order, unitId);
  }
  for (const unitId of [...content.units.keys()].sort()) {
    const prior = previous?.packs.find((p) => p.unitId === unitId);
    let text = serializePack(buildPack(content, unitId, prior?.version ?? 1));
    let entry: ManifestEntry;
    if (prior && sha256(text) === prior.checksum && prior.path === packFileName(unitId)) {
      entry = prior;
    } else {
      const version = prior ? prior.version + 1 : 1;
      const pack = buildPack(content, unitId, version);
      text = serializePack(pack);
      entry = {
        unitId,
        version,
        path: packFileName(unitId),
        checksum: sha256(text),
        itemCount: pack.exercises.length,
        publishedAt: now.toISOString(),
      };
      changed.push(unitId);
    }
    files.set(entry.path, text);
    packs.push(entry);
  }
  const manifest: ContentManifest = {
    formatVersion: PACK_FORMAT_VERSION,
    packs,
    retiredItemIds: previous?.retiredItemIds ?? [],
  };
  files.set(MANIFEST_FILE, JSON.stringify(manifest, null, 2) + "\n");
  return { manifest, files, changed };
}

export async function readManifest(outDir: string): Promise<ContentManifest | undefined> {
  const file = path.join(outDir, MANIFEST_FILE);
  if (!existsSync(file)) return undefined;
  return JSON.parse(await readFile(file, "utf8")) as ContentManifest;
}

/**
 * Builds the bundled packs from `contentDir` into `outDir`.
 * With `check`, writes nothing; `stale` lists the files that are missing or out of date.
 */
export async function bundleContent(
  contentDir: string,
  outDir: string,
  options: { check?: boolean; now?: Date } = {},
): Promise<{ result: BundleResult; stale: string[] }> {
  const content = await readAuthoredContent(contentDir);
  const result = bundle(content, await readManifest(outDir), options.now ?? new Date());
  const stale: string[] = [];
  for (const [name, text] of result.files) {
    const file = path.join(outDir, name);
    const current = existsSync(file) ? await readFile(file, "utf8") : undefined;
    if (current !== text) stale.push(name);
  }
  if (!options.check) {
    await mkdir(outDir, { recursive: true });
    for (const name of stale) await writeFile(path.join(outDir, name), result.files.get(name)!);
  }
  return { result, stale };
}
