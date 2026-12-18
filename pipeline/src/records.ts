// Recorded runs: real model outputs stored by the pipeline (docs/05-exercise-types.md,
// "How keys are verified"). Records live in content/records/<exerciseId>.json and are
// not shipped in packs. Verification re-scores them offline, so CI never calls a model.
import { mkdir, readdir, readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { z } from "zod";

/**
 * Which prompt of the item a run belongs to: an option index (Pick the Better Prompt), "key" or
 * "distractor" (Build the Prompt), "prompt" (Predict What the AI Will Say), or "reference" and
 * "weak-N" (Prompt Duel reference prompts).
 */
export const RecordOptionSchema = z.union([z.int().nonnegative(), z.string().regex(/^(key|distractor|prompt|reference|weak-\d+)$/)]);
export type RecordOption = z.infer<typeof RecordOptionSchema>;

export const RecordUsageSchema = z.object({ inputTokens: z.int().nonnegative(), outputTokens: z.int().nonnegative() }).strict();

export const RecordOutputSchema = z
  .object({
    text: z.string(),
    /** Reviewer label: which Predict option this output matches (null when none). */
    label: z.int().nonnegative().nullable().optional(),
    usage: RecordUsageSchema.optional(),
    costUSD: z.number().nonnegative().optional(),
  })
  .strict();
export type RecordOutput = z.infer<typeof RecordOutputSchema>;

/** One set of runs: one prompt on one model, recorded together. Older sets are kept, never overwritten. */
export const RecordRunSchema = z
  .object({
    model: z.string().min(1),
    option: RecordOptionSchema,
    outputs: z.array(RecordOutputSchema).min(1),
    provider: z.string().min(1).optional(),
    /** When this set was recorded. Sets without it date from the file's `recordedAt`. */
    recordedAt: z.iso.datetime().optional(),
    /** Always "default" today: runs use each provider's default temperature (decided 2026-12-17). */
    temperature: z.literal("default").optional(),
    systemPromptVersion: z.string().min(1).optional(),
    /** The exact messages sent, so a reviewer can see what was run. */
    prompt: z
      .object({
        system: z.string().optional(),
        messages: z.array(z.object({ role: z.enum(["user", "assistant"]), content: z.string() }).strict()).min(1),
      })
      .strict()
      .optional(),
    chipIds: z.array(z.string().min(1)).optional(),
    /** True when sent through the provider's Batch API, false for the sync fallback, absent for fixtures. */
    batch: z.boolean().optional(),
    /** "fixture" when outputs came from a fixture file (dry runs and tests), not a real model. */
    source: z.enum(["model", "fixture"]).optional(),
  })
  .strict();
export type RecordRun = z.infer<typeof RecordRunSchema>;

export const RecordFileSchema = z
  .object({
    exerciseId: z.string().min(1),
    /** When the newest set was recorded. */
    recordedAt: z.iso.datetime(),
    runs: z.array(RecordRunSchema).min(1),
  })
  .strict();
export type RecordFile = z.infer<typeof RecordFileSchema>;

const runTime = (record: RecordFile, run: RecordRun) => run.recordedAt ?? record.recordedAt;

/**
 * The runs verification scores: for each model and option, only the newest set, and only models in
 * `pinned` when given. A re-run adds a newer set, so it replaces the old one for scoring without
 * deleting it, and runs on a retired model stop counting once it leaves the pinned list.
 */
export function currentRuns(record: RecordFile, pinned?: readonly string[]): RecordFile {
  const runs = pinned ? record.runs.filter((r) => pinned.includes(r.model)) : record.runs;
  const newest = new Map<string, string>();
  for (const r of runs) {
    const key = `${r.model}\u0000${r.option}`;
    const t = runTime(record, r);
    if ((newest.get(key) ?? "") < t) newest.set(key, t);
  }
  return { ...record, runs: runs.filter((r) => runTime(record, r) === newest.get(`${r.model}\u0000${r.option}`)) };
}

/** Adds new sets to a record file (creating it when there is none). Existing sets stay as they are. */
export function appendRuns(existing: RecordFile | undefined, exerciseId: string, runs: RecordRun[], recordedAt: string): RecordFile {
  const stamped = runs.map((r) => ({ ...r, recordedAt: r.recordedAt ?? recordedAt }));
  if (!existing) return { exerciseId, recordedAt, runs: stamped };
  // Give old unstamped sets their file date before the file date moves forward.
  const old = existing.runs.map((r) => ({ ...r, recordedAt: runTime(existing, r) }));
  return { exerciseId, recordedAt, runs: [...old, ...stamped] };
}

export interface RecordStore {
  /** Returns the record file for an exercise, undefined when there is none, or an error message. */
  load(exerciseId: string): Promise<RecordFile | undefined | { error: string }>;
  /** Path stored in `verification.recordsPath`. */
  pathFor(exerciseId: string): string;
  /** Writes a record file. Stores that can't write throw. */
  save?(record: RecordFile): Promise<void>;
  /** Ids of every exercise with a record file. */
  list?(): Promise<string[]>;
}

export function fileRecordStore(dir: string, relativeTo: string): RecordStore {
  const file = (id: string) => path.join(dir, `${id}.json`);
  return {
    pathFor: (id) => path.relative(relativeTo, file(id)),
    async save(record) {
      RecordFileSchema.parse(record);
      await mkdir(dir, { recursive: true });
      await writeFile(file(record.exerciseId), JSON.stringify(record, null, 2) + "\n");
    },
    async list() {
      try {
        return (await readdir(dir)).filter((f) => f.endsWith(".json")).map((f) => f.slice(0, -5)).sort();
      } catch {
        return [];
      }
    },
    async load(id) {
      let raw: string;
      try {
        raw = await readFile(file(id), "utf8");
      } catch {
        return undefined;
      }
      try {
        const parsed = RecordFileSchema.safeParse(JSON.parse(raw));
        if (!parsed.success) return { error: parsed.error.issues.map((i) => `${i.path.join(".")}: ${i.message}`).join("; ") };
        if (parsed.data.exerciseId !== id) return { error: `record file is for "${parsed.data.exerciseId}", not "${id}"` };
        return parsed.data;
      } catch (e) {
        return { error: e instanceof Error ? e.message : String(e) };
      }
    },
  };
}

/** A store backed by an in-memory map, for tests. */
export function memoryRecordStore(records: Record<string, RecordFile>): RecordStore {
  return {
    pathFor: (id) => `records/${id}.json`,
    load: async (id) => records[id],
    save: async (r) => {
      records[r.exerciseId] = RecordFileSchema.parse(r);
    },
    list: async () => Object.keys(records).sort(),
  };
}

/** Minimum evidence for any recorded-run item (decided 2026-12-17). */
export const MIN_MODELS = 2;
export const MIN_RUNS_PER_MODEL = 5;

export const THRESHOLDS = {
  /** Pick the Better Prompt and Build the Prompt: the key passes the fixed checks this often or more... */
  keyPassRate: 0.8,
  /** ...and every other option passes this often or less. */
  otherPassRate: 0.4,
  /** Predict What the AI Will Say: the key behavior shows up this often or more on every model... */
  predictKeyRate: 0.7,
  /** ...and each distractor behavior this often or less. */
  predictDistractorRate: 0.1,
  /** Prompt Duel: the reference prompt passes every requirement this often or more (over all runs)... */
  duelReferencePassRate: 0.8,
  /** ...and each weak prompt fails at least one requirement this often or more. */
  duelWeakFailRate: 0.6,
} as const;
