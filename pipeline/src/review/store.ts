// Review logic (issue #26), separate from the HTTP server so it is easy to test.
// Decisions are saved in the batch file. Only approved items that pass verification move into
// content/exercises/static, which is the only place packs are built from.
import { existsSync } from "node:fs";
import { writeFile } from "node:fs/promises";
import path from "node:path";
import type { CheckResult } from "../checks/types.ts";
import { readBatch, writeBatch, listBatches, type Batch } from "../drafts.ts";
import { currentRuns, type RecordStore } from "../records.ts";
import { verifyItemDetailed, type VerifyDeps } from "../verify.ts";

type JSONObject = Record<string, unknown>;

export interface ReviewDeps {
  contentDir: string;
  verify: VerifyDeps;
  records: RecordStore;
  pinnedModels?: readonly string[];
  reviewer: string;
  now?: () => Date;
}

const stamp = (deps: ReviewDeps) => (deps.now?.() ?? new Date()).toISOString().replace(/\.\d{3}Z$/, "Z");

/** The item as it will be stored: review-only fields removed. */
export function cleanItem(item: JSONObject): JSONObject {
  const { _reviewHints: _h, ...rest } = item;
  return rest;
}

export interface ReviewItem {
  item: JSONObject;
  hints: string[];
  decision: Batch["decisions"][string];
  results: CheckResult[];
  passed: boolean;
  /** Recorded-run items: the current runs, for the run view and label mode. */
  runs?: { model: string; option: string | number; outputs: { text: string; label?: number | null }[] }[];
}

export async function batchSummaries(deps: ReviewDeps) {
  const out = [];
  for (const id of await listBatches(deps.contentDir)) {
    const b = await readBatch(deps.contentDir, id);
    const counts = { pending: 0, approved: 0, rejected: 0 };
    for (const d of Object.values(b.decisions)) counts[d.status]++;
    out.push({ id, source: b.source, unitId: b.unitId, items: b.items.length, failed: b.failed?.length ?? 0, ...counts });
  }
  return out;
}

export async function reviewItem(item: JSONObject, batch: Batch, deps: ReviewDeps): Promise<ReviewItem> {
  const id = String(item.id);
  const { results } = await verifyItemDetailed(cleanItem(item), { ...deps.verify, records: deps.records, pinnedModels: deps.pinnedModels });
  let runs: ReviewItem["runs"];
  const rec = await deps.records.load(id);
  if (rec && !("error" in rec)) runs = currentRuns(rec, deps.pinnedModels).runs.map((r) => ({ model: r.model, option: r.option, outputs: r.outputs.map((o) => ({ text: o.text, label: o.label })) }));
  return {
    item,
    hints: Array.isArray(item._reviewHints) ? (item._reviewHints as string[]) : [],
    decision: batch.decisions[id] ?? { status: "pending" },
    results,
    passed: results.every((r) => r.status !== "fail"),
    runs,
  };
}

export async function loadReview(batchId: string, deps: ReviewDeps) {
  const batch = await readBatch(deps.contentDir, batchId);
  const items = [];
  for (const item of batch.items) items.push(await reviewItem(item, batch, deps));
  return { id: batch.id, source: batch.source, unitId: batch.unitId, failed: batch.failed ?? [], items };
}

export class ReviewError extends Error {}

function find(batch: Batch, itemId: string): number {
  const i = batch.items.findIndex((x) => x.id === itemId);
  if (i < 0) throw new ReviewError(`No item ${itemId} in batch ${batch.id}`);
  return i;
}

/** Approve or reject. Approving an item that fails verification is refused. */
export async function decide(batchId: string, itemId: string, status: "approved" | "rejected" | "pending", note: string | undefined, deps: ReviewDeps): Promise<ReviewItem> {
  const batch = await readBatch(deps.contentDir, batchId);
  const item = batch.items[find(batch, itemId)]!;
  const reviewed = await reviewItem(item, batch, deps);
  if (status === "approved" && !reviewed.passed) {
    throw new ReviewError(`${itemId} fails verification, so it can't be approved: ${reviewed.results.filter((r) => r.status === "fail").map((r) => r.id).join(", ")}`);
  }
  const prev = batch.decisions[itemId] ?? { status: "pending" as const };
  batch.decisions[itemId] = { ...prev, status, ...(note ? { note } : {}), decidedAt: stamp(deps), decidedBy: deps.reviewer };
  await writeBatch(deps.contentDir, batch);
  return { ...reviewed, decision: batch.decisions[itemId]! };
}

/** Replaces an item with an edited version, re-runs verification, and puts it back to pending. */
export async function edit(batchId: string, itemId: string, edited: JSONObject, deps: ReviewDeps): Promise<ReviewItem> {
  const batch = await readBatch(deps.contentDir, batchId);
  const i = find(batch, itemId);
  if (edited.id !== itemId) throw new ReviewError("an edit can't change the item id");
  batch.items[i] = edited;
  const prev = batch.decisions[itemId] ?? { status: "pending" as const };
  batch.decisions[itemId] = { ...prev, status: "pending", editedAt: stamp(deps) };
  await writeBatch(deps.contentDir, batch);
  return reviewItem(edited, batch, deps);
}

/** Label mode (Predict What the AI Will Say): which option a recorded output matches, or null for none. */
export async function label(itemId: string, model: string, outputIndex: number, value: number | null, deps: ReviewDeps): Promise<void> {
  const rec = await deps.records.load(itemId);
  if (!rec || "error" in rec) throw new ReviewError(`No usable record file for ${itemId}`);
  if (!deps.records.save) throw new ReviewError("record store is read-only");
  const cur = currentRuns(rec, deps.pinnedModels);
  const run = cur.runs.find((r) => r.model === model);
  if (!run || !run.outputs[outputIndex]) throw new ReviewError(`No output ${outputIndex} for ${model}`);
  run.outputs[outputIndex]!.label = value;
  // `cur.runs` holds the same objects as `rec.runs`, so saving `rec` keeps older sets too.
  await deps.records.save(rec);
}

/**
 * Moves approved items that still pass verification into content/exercises/static (stamping
 * reviewedBy and reviewedAt) and removes them from the batch. Returns the moved ids.
 */
export async function moveApproved(batchId: string, deps: ReviewDeps): Promise<{ moved: string[]; skipped: { id: string; reason: string }[] }> {
  const batch = await readBatch(deps.contentDir, batchId);
  const moved: string[] = [];
  const skipped: { id: string; reason: string }[] = [];
  const keep: JSONObject[] = [];
  for (const item of batch.items) {
    const id = String(item.id);
    const d = batch.decisions[id];
    if (d?.status !== "approved") {
      keep.push(item);
      continue;
    }
    const reviewed = await reviewItem(item, batch, deps);
    const file = path.join(deps.contentDir, "exercises", "static", `${id}.json`);
    if (!reviewed.passed) skipped.push({ id, reason: "fails verification now" });
    else if (existsSync(file)) skipped.push({ id, reason: `${path.basename(file)} already exists` });
    else {
      const out = { ...cleanItem(item), reviewedBy: d.decidedBy ?? deps.reviewer, reviewedAt: d.decidedAt ?? stamp(deps) };
      await writeFile(file, JSON.stringify(out, null, 2) + "\n");
      moved.push(id);
      continue;
    }
    keep.push(item);
  }
  batch.items = keep;
  await writeBatch(deps.contentDir, batch);
  return { moved, skipped };
}
