import { cp, mkdtemp, readFile, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { describe, expect, it } from "vitest";
import {
  bundle,
  bundleContent,
  checkUnitGraph,
  MANIFEST_FILE,
  packFileName,
  readAuthoredContent,
  sha256,
  type AuthoredContent,
  type ContentPack,
} from "../src/pack.ts";
import { REPO_ROOT } from "./helpers.ts";

const CONTENT = path.join(REPO_ROOT, "content");
const BUNDLED = path.join(REPO_ROOT, "ios", "LearnApp", "Resources", "ContentPacks");
const NOW = new Date("2026-12-03T00:00:00.000Z");

const TEACH_CARD = {
  id: "tc_u01_9001",
  type: "teachCard",
  unitId: "u01",
  concepts: ["strings"],
  language: "javascript",
  basedOn: [],
  payload: {
    title: "Strings and numbers",
    body: "Text in quotes is a string. Adding a string and a number joins them.",
    code: ['"2" + 2  // "22"'],
    glossaryTerm: "string",
    highlightLine: 0,
  },
};

function clone(content: AuthoredContent): AuthoredContent {
  return structuredClone(content);
}

describe("content packs", () => {
  it("packs every unit with its lessons and exercises", async () => {
    const content = await readAuthoredContent(CONTENT);
    const { manifest, files } = bundle(content, undefined, NOW);
    expect(manifest.packs.map((p) => p.unitId)).toEqual([...content.units.keys()].sort());
    for (const entry of manifest.packs) {
      const text = files.get(entry.path)!;
      expect(sha256(text)).toBe(entry.checksum);
      const pack = JSON.parse(text) as ContentPack;
      expect(pack.version).toBe(1);
      expect(pack.units.map((u) => u.id)).toEqual([entry.unitId]);
      expect(pack.exercises.length).toBe(entry.itemCount);
      expect(pack.exercises.every((e) => e.unitId === entry.unitId)).toBe(true);
    }
  });

  it("keeps the version when nothing changed and bumps it when content changes", async () => {
    const content = await readAuthoredContent(CONTENT);
    const first = bundle(content, undefined, NOW);
    const again = bundle(content, first.manifest, new Date("2027-01-01T00:00:00.000Z"));
    expect(again.changed).toEqual([]);
    expect(again.manifest).toEqual(first.manifest);

    const edited = clone(content);
    edited.exercises[0]!.explanation = "Changed.";
    const bumped = bundle(edited, first.manifest, new Date("2027-01-01T00:00:00.000Z"));
    const unitId = String(edited.exercises[0]!.unitId);
    const entry = bumped.manifest.packs.find((p) => p.unitId === unitId)!;
    expect(bumped.changed).toEqual([unitId]);
    expect(entry.version).toBe(2);
    expect(entry.publishedAt).toBe("2027-01-01T00:00:00.000Z");
    expect((JSON.parse(bumped.files.get(packFileName(unitId))!) as ContentPack).version).toBe(2);
  });

  it("rejects a lesson that points at a missing exercise", async () => {
    const content = clone(await readAuthoredContent(CONTENT));
    (content.lessons[0]!.exercises as unknown[]).push({ kind: "static", id: "po_u01_9999" });
    expect(() => bundle(content, undefined, NOW)).toThrow(/po_u01_9999/);
  });

  it("reads a teach card from content/exercises and packs it with its lesson", async () => {
    const dir = await mkdtemp(path.join(tmpdir(), "content-"));
    await cp(CONTENT, dir, { recursive: true });
    await writeFile(path.join(dir, "exercises", "static", "tc_u01_9001.json"), JSON.stringify(TEACH_CARD));
    const lessonFile = path.join(dir, "lessons", "u01-l01.json");
    const lesson = JSON.parse(await readFile(lessonFile, "utf8"));
    lesson.exercises.unshift({ kind: "teachCard", id: "tc_u01_9001" });
    await writeFile(lessonFile, JSON.stringify(lesson));

    const content = await readAuthoredContent(dir);
    const { files } = bundle(content, undefined, NOW);
    const pack = JSON.parse(files.get(packFileName("u01"))!) as ContentPack;
    expect(pack.exercises.find((e) => e.id === "tc_u01_9001")).toEqual(TEACH_CARD);
  });

  it("rejects a teach card that breaks the teach card rules", async () => {
    const bad = [
      { ...TEACH_CARD, payload: { ...TEACH_CARD.payload, title: "  " } },
      { ...TEACH_CARD, payload: { ...TEACH_CARD.payload, code: ["1", "2", "3", "4", "5", "6", "7"] } },
      { ...TEACH_CARD, payload: { ...TEACH_CARD.payload, highlightLine: 1 } },
      { ...TEACH_CARD, explanation: "Teach cards have no answer to explain." },
    ];
    for (const card of bad) {
      const dir = await mkdtemp(path.join(tmpdir(), "content-"));
      await cp(CONTENT, dir, { recursive: true });
      await writeFile(path.join(dir, "exercises", "static", "tc_u01_9001.json"), JSON.stringify(card));
      await expect(readAuthoredContent(dir)).rejects.toThrow(/tc_u01_9001/);
    }
  });

  it("rejects a lesson that points at a missing teach card", async () => {
    const content = clone(await readAuthoredContent(CONTENT));
    (content.lessons[0]!.exercises as unknown[]).push({ kind: "teachCard", id: "tc_u01_9999" });
    expect(() => bundle(content, undefined, NOW)).toThrow(/tc_u01_9999/);
    const asStatic = clone(await readAuthoredContent(CONTENT));
    asStatic.exercises.push(structuredClone(TEACH_CARD));
    (asStatic.lessons[0]!.exercises as unknown[]).push({ kind: "static", id: "tc_u01_9001" });
    expect(() => bundle(asStatic, undefined, NOW)).toThrow(/tc_u01_9001/);
  });

  it("rejects a lesson or exercise whose unit does not exist", async () => {
    const base = await readAuthoredContent(CONTENT);
    const lesson = clone(base);
    lesson.lessons[0]!.unitId = "u99";
    expect(() => bundle(lesson, undefined, NOW)).toThrow(/u99/);
    const exercise = clone(base);
    exercise.exercises[0]!.unitId = "u99";
    expect(() => bundle(exercise, undefined, NOW)).toThrow(/u99/);
  });

  it("rejects a lesson its unit does not list", async () => {
    const content = clone(await readAuthoredContent(CONTENT));
    content.lessons.push({ ...content.lessons[0]!, id: "u01-l99" });
    expect(() => bundle(content, undefined, NOW)).toThrow(/u01-l99/);
  });

  it("rejects a unit whose first lesson is missing", async () => {
    const content = clone(await readAuthoredContent(CONTENT));
    const unit = content.units.get("u01")!;
    unit.lessonIds = ["u01-typo", ...(unit.lessonIds as string[])];
    expect(() => bundle(content, undefined, NOW)).toThrow(/u01-typo/);
  });

  it("packs the unit graph fields", async () => {
    const { files } = bundle(await readAuthoredContent(CONTENT), undefined, NOW);
    const pack = JSON.parse(files.get(packFileName("u01"))!) as ContentPack;
    expect(pack.units[0]!.prerequisites).toEqual([]);
    expect(pack.units[0]!.skippableBy).toEqual(["builder", "shipper"]);
  });

  it("rejects a unit file without the unit graph fields or with bad values", async () => {
    const bad: ((u: Record<string, unknown>) => void)[] = [
      (u) => delete u.prerequisites,
      (u) => delete u.skippableBy,
      (u) => (u.skippableBy = ["expert"]),
      (u) => (u.skippableBy = ["builder", "builder"]),
      (u) => (u.prerequisites = ["u01"]),
    ];
    for (const edit of bad) {
      const dir = await mkdtemp(path.join(tmpdir(), "content-"));
      await cp(CONTENT, dir, { recursive: true });
      const file = path.join(dir, "units", "u01.json");
      const unit = JSON.parse(await readFile(file, "utf8"));
      edit(unit);
      await writeFile(file, JSON.stringify(unit));
      await expect(readAuthoredContent(dir)).rejects.toThrow(/u01\.json/);
    }
  });

  describe("unit graph", () => {
    const unit = (id: string, prerequisites: string[], skippableBy: string[]) => ({
      id,
      title: id,
      concepts: [],
      basedOn: [],
      lessonIds: [],
      checkpointLessonId: `${id}-cp`,
      prerequisites,
      skippableBy,
    });
    const graph = (...units: ReturnType<typeof unit>[]): AuthoredContent => ({
      units: new Map(units.map((u) => [u.id, u])),
      lessons: [],
      exercises: [],
    });

    it("accepts the launch shape: runs of skippable units at the start", () => {
      const content = graph(
        unit("u01", [], ["builder", "shipper"]),
        unit("u02", [], ["shipper"]),
        unit("u03", ["u01", "u02"], ["shipper"]),
        unit("u09", ["u03"], []),
      );
      expect(() => checkUnitGraph(content)).not.toThrow();
    });

    it("rejects a prerequisite that is later on the path, itself, or missing", () => {
      expect(() => checkUnitGraph(graph(unit("u01", ["u02"], []), unit("u02", [], [])))).toThrow(/earlier/);
      expect(() => checkUnitGraph(graph(unit("u01", ["u07"], [])))).toThrow(/u07/);
    });

    it("rejects a gap in a profile's skippable run", () => {
      const content = graph(unit("u01", [], ["builder"]), unit("u02", [], []), unit("u03", [], ["builder"]));
      expect(() => checkUnitGraph(content)).toThrow(/u03.*builder/);
    });

    it("needs 5 static graded checkpoint items for a skippable unit once the checkpoint exists", () => {
      const content = graph(unit("u01", [], ["builder"]));
      expect(() => checkUnitGraph(content)).not.toThrow();
      const ids = ["a", "b", "c", "d", "e"];
      content.exercises = ids.map((id) => ({ id, type: "sortIt", unitId: "u01" }));
      content.exercises.push({ id: "tc", type: "teachCard", unitId: "u01" });
      const refs = (n: number) => [
        { kind: "teachCard", id: "tc" },
        { kind: "pool", pool: "spotTheBug" },
        ...ids.slice(0, n).map((id) => ({ kind: "static", id })),
      ];
      content.lessons = [{ id: "u01-cp", unitId: "u01", exercises: refs(4) }];
      expect(() => checkUnitGraph(content)).toThrow(/at least 5.*found 4/);
      content.lessons = [{ id: "u01-cp", unitId: "u01", exercises: refs(5) }];
      expect(() => checkUnitGraph(content)).not.toThrow();
    });
  });

  it("the packs bundled in the iOS app are up to date with content/", async () => {
    const { stale } = await bundleContent(CONTENT, BUNDLED, { check: true });
    expect(stale, "run `pnpm bundle-packs` in pipeline/").toEqual([]);
  });

  it("writes the manifest and packs to a folder", async () => {
    const out = await mkdtemp(path.join(tmpdir(), "packs-"));
    const { result } = await bundleContent(CONTENT, out, { now: NOW });
    const manifest = JSON.parse(await readFile(path.join(out, MANIFEST_FILE), "utf8"));
    expect(manifest).toEqual(result.manifest);
    const { stale } = await bundleContent(CONTENT, out, { check: true });
    expect(stale).toEqual([]);
  });
});
