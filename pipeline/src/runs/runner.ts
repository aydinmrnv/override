// Recorded-runs runner (docs/07-content-pipeline.md, Recorded runs; issue #135).
// Sends every prompt an item needs to each pinned model, 5 runs each, stores the outputs as run
// records next to the content (content/records/<id>.json), and logs the cost of every run.
// It never decides pass or fail: `pnpm content verify` scores the records with the item's fixed checks.
import { MIN_RUNS_PER_MODEL, appendRuns, type RecordFile, type RecordRun, type RecordStore } from "../records.ts";
import type { PinnedModel } from "./models.ts";
import { runCostUSD } from "./models.ts";
import type { RecordJob } from "./prompts.ts";
import { estimateTokens, type BatchOptions, type Provider, type RunRequest, type RunResult } from "./providers.ts";

/** Small token budget per run: recorded prompts ask for short answers (CLAUDE.md, cost discipline). */
export const DEFAULT_MAX_TOKENS = 800;
/** Below this many requests for one model, the sync endpoint is used instead of the Batch API. */
export const DEFAULT_SYNC_BELOW = 20;
/** Output size assumed when estimating cost before a run. */
export const ESTIMATED_OUTPUT_TOKENS = 300;

export interface RecordOptions {
  models: readonly PinnedModel[];
  /** Provider for each model's `provider` id. A fixture provider can stand in for all of them. */
  providers: Record<string, Provider>;
  store: RecordStore;
  runsPerModel?: number;
  maxTokens?: number;
  syncBelow?: number;
  /** Mark the stored runs as fixture output (dry runs and tests). Verification rejects fixture runs. */
  fixture?: boolean;
  batch?: BatchOptions;
  concurrency?: number;
  now?: () => Date;
  log?: (line: string) => void;
}

export interface ModelCost {
  model: string;
  requests: number;
  inputTokens: number;
  outputTokens: number;
  costUSD: number;
  batch: boolean;
}

export interface RecordSummary {
  /** Items whose record file was written. */
  recorded: string[];
  /** Items with at least one failed request: nothing new is stored for them. */
  failed: { exerciseId: string; errors: string[] }[];
  costs: ModelCost[];
  totalCostUSD: number;
}

interface Slot {
  job: RecordJob;
  model: PinnedModel;
  runIndex: number;
}

/** Request keys for one run. Both providers accept [A-Za-z0-9_-]; short keys stay under their length limits. */
export function planRequests(jobs: RecordJob[], models: readonly PinnedModel[], runsPerModel: number) {
  const slots = new Map<string, Slot>();
  const byModel = new Map<string, RunRequest[]>();
  let n = 0;
  for (const model of models) {
    const reqs: RunRequest[] = [];
    for (const job of jobs) {
      for (let runIndex = 0; runIndex < runsPerModel; runIndex++) {
        const key = `r${n++}`;
        slots.set(key, { job, model, runIndex });
        reqs.push({ key, model: model.id, prompt: job.prompt, maxTokens: 0, tag: { exerciseId: job.exerciseId, option: String(job.option), runIndex } });
      }
    }
    byModel.set(model.id, reqs);
  }
  return { slots, byModel };
}

export interface Estimate {
  items: number;
  prompts: number;
  requests: number;
  costs: ModelCost[];
  totalCostUSD: number;
}

/** What a run would send and roughly cost, without sending anything (`--dry-run`). */
export function estimate(jobs: RecordJob[], models: readonly PinnedModel[], runsPerModel = MIN_RUNS_PER_MODEL, syncBelow = DEFAULT_SYNC_BELOW): Estimate {
  const inputTokens = jobs.reduce((sum, j) => sum + estimateTokens((j.prompt.system ?? "") + j.prompt.messages.map((m) => m.content).join("\n")), 0) * runsPerModel;
  const requests = jobs.length * runsPerModel;
  const costs = models.map((model) => {
    const batch = requests >= syncBelow;
    const outputTokens = requests * ESTIMATED_OUTPUT_TOKENS;
    return { model: model.id, requests, inputTokens, outputTokens, batch, costUSD: runCostUSD(model, { inputTokens, outputTokens }, batch) };
  });
  return {
    items: new Set(jobs.map((j) => j.exerciseId)).size,
    prompts: jobs.length,
    requests: requests * models.length,
    costs,
    totalCostUSD: costs.reduce((s, c) => s + c.costUSD, 0),
  };
}

async function mapLimit<T, R>(items: T[], limit: number, fn: (item: T) => Promise<R>): Promise<R[]> {
  const out: R[] = new Array(items.length);
  let next = 0;
  await Promise.all(
    Array.from({ length: Math.min(limit, items.length) }, async () => {
      while (next < items.length) {
        const i = next++;
        out[i] = await fn(items[i]!);
      }
    }),
  );
  return out;
}

/** The output the checks score: the raw text, or one field of a forced JSON answer. */
export function extractAnswer(job: RecordJob, raw: string): { text: string } | { error: string } {
  const field = job.prompt.answerField;
  if (!field) return { text: raw };
  try {
    const m = raw.trim().match(/^```(?:json)?\s*\n([\s\S]*?)\n```$/);
    const value = JSON.parse(m ? m[1]! : raw) as Record<string, unknown>;
    const text = value?.[field];
    return typeof text === "string" ? { text } : { error: `JSON answer has no string "${field}"` };
  } catch {
    return { error: "the reply was not valid JSON" };
  }
}

export const formatUSD = (x: number) => `$${x.toFixed(x < 0.01 ? 6 : 4)}`;

export async function recordJobs(jobs: RecordJob[], opts: RecordOptions): Promise<RecordSummary> {
  const runsPerModel = opts.runsPerModel ?? MIN_RUNS_PER_MODEL;
  const maxTokens = opts.maxTokens ?? DEFAULT_MAX_TOKENS;
  const syncBelow = opts.syncBelow ?? DEFAULT_SYNC_BELOW;
  const log = opts.log ?? (() => {});
  const recordedAt = (opts.now?.() ?? new Date()).toISOString().replace(/\.\d{3}Z$/, "Z");
  const { slots, byModel } = planRequests(jobs, opts.models, runsPerModel);

  const results = new Map<string, RunResult>();
  const costs: ModelCost[] = [];
  const usedBatch = new Map<string, boolean>();
  for (const model of opts.models) {
    const provider = opts.providers[model.provider];
    if (!provider) throw new Error(`no provider configured for ${model.provider} (model ${model.id})`);
    const reqs = (byModel.get(model.id) ?? []).map((r) => ({ ...r, maxTokens: r.prompt.maxTokens ?? maxTokens }));
    if (reqs.length === 0) continue;
    const batch = !opts.fixture && reqs.length >= syncBelow;
    usedBatch.set(model.id, batch);
    log(`${model.id}: ${reqs.length} request(s) via ${opts.fixture ? "fixtures" : batch ? "Batch API" : "sync API"}`);
    const out = batch ? await provider.runBatch(reqs, { ...opts.batch, log }) : await mapLimit(reqs, opts.concurrency ?? 4, (r) => provider.runSync(r));
    const cost: ModelCost = { model: model.id, requests: reqs.length, inputTokens: 0, outputTokens: 0, costUSD: 0, batch };
    for (const r of out) {
      results.set(r.key, r);
      cost.inputTokens += r.usage.inputTokens;
      cost.outputTokens += r.usage.outputTokens;
      cost.costUSD += opts.fixture ? 0 : runCostUSD(model, r.usage, batch);
    }
    costs.push(cost);
    log(`${model.id}: ${cost.inputTokens} input + ${cost.outputTokens} output tokens, ${formatUSD(cost.costUSD)}`);
  }

  // Group outputs into sets: one per exercise, option, and model.
  const sets = new Map<string, { exerciseId: string; run: RecordRun; errors: string[] }>();
  for (const [key, slot] of slots) {
    const r = results.get(key);
    const setKey = `${slot.job.exerciseId}\u0000${slot.job.option}\u0000${slot.model.id}`;
    const set = sets.get(setKey) ?? {
      exerciseId: slot.job.exerciseId,
      errors: [],
      run: {
        model: slot.model.id,
        provider: slot.model.provider,
        option: slot.job.option,
        temperature: "default",
        systemPromptVersion: slot.job.prompt.systemPromptVersion,
        prompt: { ...(slot.job.prompt.system ? { system: slot.job.prompt.system } : {}), messages: slot.job.prompt.messages },
        ...(slot.job.chipIds ? { chipIds: slot.job.chipIds } : {}),
        ...(opts.fixture ? { source: "fixture" as const } : { source: "model" as const, batch: usedBatch.get(slot.model.id) ?? false }),
        outputs: [],
      } satisfies RecordRun as RecordRun,
    };
    const answer = r && r.error === undefined && r.text !== undefined ? extractAnswer(slot.job, r.text) : undefined;
    if (answer && "error" in answer) set.errors.push(`${slot.model.id} option ${slot.job.option} run ${slot.runIndex + 1}: ${answer.error}`);
    else if (!r || !answer) set.errors.push(`${slot.model.id} option ${slot.job.option} run ${slot.runIndex + 1}: ${r?.error ?? "no result"}`);
    else {
      const batch = usedBatch.get(slot.model.id) ?? false;
      set.run.outputs.push({
        text: answer.text,
        usage: r.usage,
        costUSD: opts.fixture ? 0 : Number(runCostUSD(slot.model, r.usage, batch).toFixed(8)),
      });
    }
    sets.set(setKey, set);
  }

  // An item is stored only when every one of its sets came back complete, so a record never
  // holds a half-recorded item that could pass on partial evidence.
  const byItem = new Map<string, { runs: RecordRun[]; errors: string[] }>();
  for (const s of sets.values()) {
    const entry = byItem.get(s.exerciseId) ?? { runs: [], errors: [] };
    entry.runs.push(s.run);
    entry.errors.push(...s.errors);
    byItem.set(s.exerciseId, entry);
  }

  const summary: RecordSummary = { recorded: [], failed: [], costs, totalCostUSD: costs.reduce((s, c) => s + c.costUSD, 0) };
  for (const [exerciseId, { runs, errors }] of byItem) {
    if (errors.length) {
      summary.failed.push({ exerciseId, errors });
      continue;
    }
    if (!opts.store.save) throw new Error("this record store can't write");
    const existing = await opts.store.load(exerciseId);
    if (existing && "error" in existing) {
      summary.failed.push({ exerciseId, errors: [`existing record file is invalid, fix or move it first: ${existing.error}`] });
      continue;
    }
    const next: RecordFile = appendRuns(existing, exerciseId, runs, recordedAt);
    await opts.store.save(next);
    summary.recorded.push(exerciseId);
  }
  return summary;
}

/** Item ids whose records include runs on `modelId` (for `content rerun --model`). */
export async function itemsRecordedOn(store: RecordStore, modelId: string): Promise<string[]> {
  if (!store.list) throw new Error("this record store can't list records");
  const out: string[] = [];
  for (const id of await store.list()) {
    const r = await store.load(id);
    if (r && !("error" in r) && r.runs.some((run) => run.model === modelId)) out.push(id);
  }
  return out;
}
