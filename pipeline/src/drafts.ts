// Draft batches: generated items waiting for review (docs/07-content-pipeline.md, Step 3).
// Generators (Spot the Hallucination generation, fallback generators) write a batch to
// content/drafts/<batchId>.json. The review tool records a decision per item; only approved items
// move into content/exercises, where packs are built from. Nothing in a batch is ever published.
import { existsSync } from "node:fs";
import { mkdir, readdir, readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { z } from "zod";

export const DecisionSchema = z
  .object({
    status: z.enum(["pending", "approved", "rejected"]),
    /** Why it was rejected, or what the reviewer changed. */
    note: z.string().optional(),
    decidedAt: z.iso.datetime().optional(),
    decidedBy: z.string().min(1).optional(),
    /** Set when the reviewer edited the item; the edit re-ran verification. */
    editedAt: z.iso.datetime().optional(),
  })
  .strict();
export type Decision = z.infer<typeof DecisionSchema>;

export const BatchSchema = z
  .object({
    id: z.string().regex(/^[a-z0-9][a-z0-9-]*$/),
    createdAt: z.iso.datetime(),
    /** What made it, for example "fallbacks" or "generate:spotHallucination". */
    source: z.string().min(1),
    unitId: z.string().optional(),
    /** Generation cost in USD, when a model made the items. */
    costUSD: z.number().nonnegative().optional(),
    items: z.array(z.record(z.string(), z.unknown())),
    decisions: z.record(z.string(), DecisionSchema),
    /** Items the generator produced that failed verification: kept for the failure log, never reviewable. */
    failed: z.array(z.object({ id: z.string(), reasons: z.array(z.string()) }).strict()).optional(),
  })
  .strict();
export type Batch = z.infer<typeof BatchSchema>;

export const draftsDir = (contentDir: string) => path.join(contentDir, "drafts");
export const batchFile = (contentDir: string, id: string) => path.join(draftsDir(contentDir), `${id}.json`);

export async function readBatch(contentDir: string, id: string): Promise<Batch> {
  const file = batchFile(contentDir, id);
  if (!existsSync(file)) throw new Error(`No draft batch ${id} (looked for ${file})`);
  return BatchSchema.parse(JSON.parse(await readFile(file, "utf8")));
}

export async function writeBatch(contentDir: string, batch: Batch): Promise<string> {
  BatchSchema.parse(batch);
  await mkdir(draftsDir(contentDir), { recursive: true });
  const file = batchFile(contentDir, batch.id);
  await writeFile(file, JSON.stringify(batch, null, 2) + "\n");
  return file;
}

export async function listBatches(contentDir: string): Promise<string[]> {
  const dir = draftsDir(contentDir);
  if (!existsSync(dir)) return [];
  return (await readdir(dir)).filter((f) => f.endsWith(".json")).map((f) => f.slice(0, -5)).sort();
}

/** A new batch id: `<prefix>-<yyyymmdd>-<n>`, unique among existing batches. */
export async function newBatchId(contentDir: string, prefix: string, now = new Date()): Promise<string> {
  const day = now.toISOString().slice(0, 10).replaceAll("-", "");
  const existing = new Set(await listBatches(contentDir));
  for (let n = 1; ; n++) {
    const id = `${prefix}-${day}-${n}`;
    if (!existing.has(id)) return id;
  }
}

/** Next free item id for a prefix and unit (`mc_u01_0012`), given every id already used. */
export function nextItemId(prefix: string, unitId: string, used: Iterable<string>): string {
  const re = new RegExp(`^${prefix}_${unitId}_(\\d{4})$`);
  let max = 0;
  for (const id of used) {
    const m = id.match(re);
    if (m) max = Math.max(max, Number(m[1]));
  }
  return `${prefix}_${unitId}_${String(max + 1).padStart(4, "0")}`;
}

/** Ids used anywhere: content/exercises plus every draft batch, so drafts never collide. */
export async function usedIds(contentDir: string, exerciseIds: Iterable<string>): Promise<Set<string>> {
  const used = new Set(exerciseIds);
  for (const id of await listBatches(contentDir)) {
    const b = await readBatch(contentDir, id);
    for (const item of b.items) used.add(String(item.id));
    for (const f of b.failed ?? []) used.add(f.id);
  }
  return used;
}
