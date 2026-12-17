// Per-model prices. Prices change, so they live in config and can be replaced without a deploy
// through the AI_PRICES_JSON secret (same shape as DEFAULT_PRICES). Logic never hardcodes a price.
// Check current prices before launch: docs/06-ai-system.md, Pricing reference.

import type { TokenUsage } from "./types.ts";

export interface ModelPrice {
  /** USD per million uncached input tokens. */
  inputPerMTok: number;
  /** USD per million output tokens. */
  outputPerMTok: number;
  /** USD per million input tokens read from cache. */
  cachedInputPerMTok: number;
  /** USD per million input tokens written to cache. Defaults to the input price. */
  cacheWritePerMTok?: number;
}

export type PriceTable = Record<string, ModelPrice>;

/** Defaults as of 2026-12-17. Sources: Claude pricing docs, Gemini API pricing page. */
export const DEFAULT_PRICES: PriceTable = {
  "claude-haiku-5-5": { inputPerMTok: 0.10, outputPerMTok: 0.50, cachedInputPerMTok: 0.01, cacheWritePerMTok: 0.125 },
  "gemini-2.5-flash-lite": { inputPerMTok: 0.10, outputPerMTok: 0.40, cachedInputPerMTok: 0.01 },
};

/** Reads AI_PRICES_JSON when set; entries there override the defaults model by model. */
export function loadPrices(raw: string | undefined): PriceTable {
  if (!raw) return { ...DEFAULT_PRICES };
  const parsed = JSON.parse(raw) as PriceTable;
  return { ...DEFAULT_PRICES, ...parsed };
}

/** Cost of one call in USD, rounded to 6 decimals (the ai_calls.cost_usd precision). */
export function costUSD(prices: PriceTable, model: string, usage: TokenUsage): number {
  const price = prices[model];
  if (!price) throw new Error(`No price configured for model ${model}`);
  const uncached = Math.max(0, usage.inputTokens - usage.cachedTokens - usage.cacheWriteTokens);
  const cost = uncached * price.inputPerMTok +
    usage.cachedTokens * price.cachedInputPerMTok +
    usage.cacheWriteTokens * (price.cacheWritePerMTok ?? price.inputPerMTok) +
    usage.outputTokens * price.outputPerMTok;
  // `cost` is in millionths of a dollar here. Never log a paid call as $0.
  const micros = cost > 0 ? Math.max(1, Math.round(cost)) : 0;
  return micros / 1_000_000;
}
