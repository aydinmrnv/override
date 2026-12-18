// `pnpm content generate`: runs a generator and writes a review batch (issue #25).
import type { LinkChecker } from "../checks/links.ts";
import type { CheckResult } from "../checks/types.ts";
import { nextItemId, type Batch } from "../drafts.ts";
import { runCostUSD, type PinnedModel } from "../runs/models.ts";
import type { Provider, RunRequest } from "../runs/providers.ts";
import { estimateTokens } from "../runs/providers.ts";
import { verifyItem } from "../verify.ts";
import {
  draftToItem,
  DRAFT_JSON_SCHEMA,
  DraftSchema,
  GENERATION_PROMPT_VERSION,
  generationChecks,
  planGeneration,
  SYSTEM_PROMPT,
  userMessage,
  type GenerationSpec,
} from "./spotHallucination.ts";

/**
 * The strong model for content generation (docs/00-decisions.md: "Content generation uses a stronger
 * model via Batch API"). Override with GENERATION_MODEL_JSON (same shape as a pinned model).
 */
export const GENERATION_MODEL: PinnedModel = { id: "claude-sonnet-5-5", provider: "anthropic", inputPerMTok: 2, outputPerMTok: 10, batchDiscount: 0.5 };
export const GENERATION_MAX_TOKENS = 1500;

export function loadGenerationModel(raw = process.env.GENERATION_MODEL_JSON): PinnedModel {
  return raw ? (JSON.parse(raw) as PinnedModel) : GENERATION_MODEL;
}

export interface GenerateDeps {
  provider: Provider;
  model: PinnedModel;
  links: LinkChecker;
  /** Ids already used (content/exercises and other batches). New ids are added. */
  used: Set<string>;
  batchId: string;
  syncBelow?: number;
  fixture?: boolean;
  now?: () => Date;
  log?: (line: string) => void;
}

export function generationRequests(spec: GenerationSpec, count: number, model: string): { reqs: RunRequest[]; plan: ReturnType<typeof planGeneration> } {
  const plan = planGeneration(spec, count);
  const reqs = plan.map((p) => ({
    key: `g${p.index}`,
    model,
    maxTokens: GENERATION_MAX_TOKENS,
    tag: { exerciseId: `g${p.index}`, option: "draft", runIndex: 0 },
    prompt: {
      system: SYSTEM_PROMPT,
      systemPromptVersion: GENERATION_PROMPT_VERSION,
      messages: [{ role: "user" as const, content: userMessage(p) }],
      jsonSchema: DRAFT_JSON_SCHEMA as unknown as Record<string, unknown>,
    },
  }));
  return { reqs, plan };
}

export function estimateGeneration(spec: GenerationSpec, count: number, model: PinnedModel, syncBelow = 20) {
  const { reqs } = generationRequests(spec, count, model.id);
  const inputTokens = reqs.reduce((n, r) => n + estimateTokens((r.prompt.system ?? "") + r.prompt.messages[0]!.content), 0);
  const outputTokens = reqs.length * 600;
  const batch = reqs.length >= syncBelow;
  return { requests: reqs.length, batch, costUSD: runCostUSD(model, { inputTokens, outputTokens }, batch) };
}

export async function generateSpotHallucination(spec: GenerationSpec, count: number, deps: GenerateDeps): Promise<Batch> {
  const log = deps.log ?? (() => {});
  const { reqs, plan } = generationRequests(spec, count, deps.model.id);
  const batchApi = !deps.fixture && reqs.length >= (deps.syncBelow ?? 20);
  log(`${deps.model.id}: ${reqs.length} request(s) via ${deps.fixture ? "fixtures" : batchApi ? "Batch API" : "sync API"}`);
  const results = batchApi ? await deps.provider.runBatch(reqs, { log }) : await Promise.all(reqs.map((r) => deps.provider.runSync(r)));

  let costUSD = 0;
  const items: Record<string, unknown>[] = [];
  const failed: { id: string; reasons: string[] }[] = [];
  for (const [i, r] of results.entries()) {
    const req = plan[i]!;
    const id = nextItemId("sth", spec.unitId, deps.used);
    deps.used.add(id);
    if (!deps.fixture) costUSD += runCostUSD(deps.model, r.usage, batchApi);
    if (r.error !== undefined || r.text === undefined) {
      failed.push({ id, reasons: [`model call failed: ${r.error ?? "no text"}`] });
      continue;
    }
    let draft;
    try {
      draft = DraftSchema.parse(JSON.parse(r.text));
    } catch (e) {
      failed.push({ id, reasons: [`reply does not match the draft schema: ${e instanceof Error ? e.message.slice(0, 200) : String(e)}`] });
      continue;
    }
    const item = draftToItem(draft, req, { id, spec });
    const checks: CheckResult[] = [...generationChecks(draft, req), ...(await verifyItem(item, { run: async () => ({ stdout: "", stderr: "", exitCode: 0, killed: false, timedOut: false, truncated: false, durationMs: 0 }), links: deps.links }))];
    const failures = checks.filter((c) => c.status === "fail").map((c) => `${c.id}: ${c.message}`);
    if (failures.length) failed.push({ id, reasons: failures });
    else {
      const warnings = checks.filter((c) => c.status === "warn").map((c) => `${c.id}: ${c.message}`);
      items.push({ ...item, ...(warnings.length ? { _reviewHints: warnings } : {}) });
    }
  }
  await deps.links.save();
  log(`${items.length} passed verification, ${failed.length} failed; cost $${costUSD.toFixed(4)}`);
  return {
    id: deps.batchId,
    createdAt: (deps.now?.() ?? new Date()).toISOString().replace(/\.\d{3}Z$/, "Z"),
    source: "generate:spotHallucination",
    unitId: spec.unitId,
    costUSD: Number(costUSD.toFixed(6)),
    items,
    decisions: Object.fromEntries(items.map((it) => [String(it.id), { status: "pending" as const }])),
    failed,
  };
}
