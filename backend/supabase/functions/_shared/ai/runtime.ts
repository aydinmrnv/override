// Builds the production AIRuntime from Supabase secrets. Nothing here is committed:
//   ANTHROPIC_API_KEY        required for live AI
//   GEMINI_API_KEY           optional; without it there is no fallback provider
//   AI_PRIMARY_MODEL         default claude-haiku-5-5 (cheapest current Haiku)
//   AI_FALLBACK_MODEL        default gemini-2.5-flash-lite
//   PROMPT_DUEL_MODEL, GRADER_MODEL   optional per-use-case overrides of the primary model
//   AI_PRICES_JSON           optional price overrides (see pricing.ts)
//   AI_TIMEOUT_MS            default 8000

import type { Db } from "../db.ts";
import { AnthropicProvider } from "./anthropic.ts";
import { GeminiProvider } from "./gemini.ts";
import { insertAICall } from "./log.ts";
import { loadPrices } from "./pricing.ts";
import { type AIRuntime, DEFAULT_TIMEOUT_MS } from "./run.ts";
import type { AIProvider } from "./types.ts";

export const DEFAULT_PRIMARY_MODEL = "claude-haiku-5-5";
export const DEFAULT_FALLBACK_MODEL = "gemini-2.5-flash-lite";

export function createAIRuntime(
  db: Db,
  env: (name: string) => string | undefined = (name) => Deno.env.get(name),
): AIRuntime {
  const anthropicKey = env("ANTHROPIC_API_KEY");
  if (!anthropicKey) throw new Error("Missing environment variable ANTHROPIC_API_KEY");
  const geminiKey = env("GEMINI_API_KEY");
  const fallback: AIProvider | undefined = geminiKey
    ? new GeminiProvider({ apiKey: geminiKey, model: env("AI_FALLBACK_MODEL") || DEFAULT_FALLBACK_MODEL })
    : undefined;
  const primaries = new Map<string, AIProvider>();

  return {
    providers(useCase) {
      const model = env(useCase.modelEnv) || env("AI_PRIMARY_MODEL") || DEFAULT_PRIMARY_MODEL;
      let primary = primaries.get(model);
      if (!primary) {
        primary = new AnthropicProvider({ apiKey: anthropicKey, model });
        primaries.set(model, primary);
      }
      return { primary, fallback };
    },
    prices: loadPrices(env("AI_PRICES_JSON")),
    log: (record) => insertAICall(db, record),
    timeoutMs: Number(env("AI_TIMEOUT_MS")) || DEFAULT_TIMEOUT_MS,
    now: () => performance.now(),
  };
}
