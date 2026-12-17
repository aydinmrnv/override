// Recorded runs: real model outputs stored by the pipeline (docs/05-exercise-types.md,
// "How keys are verified"). Records live in content/records/<exerciseId>.json and are
// not shipped in packs. Verification re-scores them offline, so CI never calls a model.
import { readFile } from "node:fs/promises";
import path from "node:path";
import { z } from "zod";

export const RecordFileSchema = z
  .object({
    exerciseId: z.string().min(1),
    recordedAt: z.iso.datetime(),
    runs: z
      .array(
        z
          .object({
            model: z.string().min(1),
            /** Option index (Pick the Better Prompt, Predict) or "key" / "distractor" (Build the Prompt). */
            option: z.union([z.int().nonnegative(), z.enum(["key", "distractor"])]),
            outputs: z
              .array(
                z
                  .object({
                    text: z.string(),
                    /** Reviewer label: which Predict option this output matches (null when none). */
                    label: z.int().nonnegative().nullable().optional(),
                  })
                  .strict(),
              )
              .min(1),
          })
          .strict(),
      )
      .min(1),
  })
  .strict();
export type RecordFile = z.infer<typeof RecordFileSchema>;

export interface RecordStore {
  /** Returns the record file for an exercise, undefined when there is none, or an error message. */
  load(exerciseId: string): Promise<RecordFile | undefined | { error: string }>;
  /** Path stored in `verification.recordsPath`. */
  pathFor(exerciseId: string): string;
}

export function fileRecordStore(dir: string, relativeTo: string): RecordStore {
  const file = (id: string) => path.join(dir, `${id}.json`);
  return {
    pathFor: (id) => path.relative(relativeTo, file(id)),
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
  return { pathFor: (id) => `records/${id}.json`, load: async (id) => records[id] };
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
} as const;
