// Pinned models for recorded runs (docs/00-decisions.md, Pivot follow-ups: "Recorded runs").
// Exact model ids only, never "latest" aliases. Prices change, so they live here as config and
// can be replaced without a code change through PINNED_MODELS_JSON (same shape as PINNED_MODELS).
// Check both providers' current prices before a big run (docs/07-content-pipeline.md, Cost estimate).
import { z } from "zod";

export const ProviderIdSchema = z.enum(["anthropic", "gemini"]);
export type ProviderId = z.infer<typeof ProviderIdSchema>;

export const PinnedModelSchema = z
  .object({
    id: z.string().min(1),
    provider: ProviderIdSchema,
    /** USD per million input tokens at the standard (non-batch) price. */
    inputPerMTok: z.number().nonnegative(),
    /** USD per million output tokens at the standard (non-batch) price. */
    outputPerMTok: z.number().nonnegative(),
    /** Multiplier on the standard price for batch requests (0.5 = 50% off). */
    batchDiscount: z.number().positive().max(1),
  })
  .strict();
export type PinnedModel = z.infer<typeof PinnedModelSchema>;

/**
 * Defaults as of 2026-12-18. The same two models the backend uses live
 * (backend/supabase/functions/_shared/ai/runtime.ts and pricing.ts), so recorded runs measure the
 * model learners actually get. Both providers' batch APIs are 50% off.
 */
export const PINNED_MODELS: readonly PinnedModel[] = [
  { id: "claude-haiku-5-5", provider: "anthropic", inputPerMTok: 0.1, outputPerMTok: 0.5, batchDiscount: 0.5 },
  { id: "gemini-2.5-flash-lite", provider: "gemini", inputPerMTok: 0.1, outputPerMTok: 0.4, batchDiscount: 0.5 },
];

/** Reads PINNED_MODELS_JSON when set (a full replacement list), else the defaults. */
export function loadPinnedModels(raw: string | undefined = process.env.PINNED_MODELS_JSON): PinnedModel[] {
  if (!raw) return [...PINNED_MODELS];
  const parsed = z.array(PinnedModelSchema).min(1).parse(JSON.parse(raw));
  for (const m of parsed) {
    if (/latest/i.test(m.id)) throw new Error(`Pinned model "${m.id}" looks like an alias; use an exact model id`);
  }
  return parsed;
}

export interface Usage {
  inputTokens: number;
  outputTokens: number;
}

/** Cost of one run in USD (unrounded; round when printing). */
export function runCostUSD(model: PinnedModel, usage: Usage, batch: boolean): number {
  const factor = batch ? model.batchDiscount : 1;
  return ((usage.inputTokens * model.inputPerMTok + usage.outputTokens * model.outputPerMTok) * factor) / 1_000_000;
}
