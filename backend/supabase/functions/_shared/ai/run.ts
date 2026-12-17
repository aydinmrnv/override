// runStructured: one live AI call with validation, retry, provider fallback, and cost logging.
// Policy (docs/06-ai-system.md):
//   * Invalid output: retry once with the same provider, then the fallback provider.
//   * Error or slower than the latency limit (8 s): fall back once to the other provider.
//   * Every attempt is logged to ai_calls with tokens, cost, latency, and success.
//   * A refusal is never retried elsewhere.
// The caller charges Sparks only after success, so a thrown error means no charge.

import { ApiError } from "../errors.ts";
import { costUSD, type PriceTable } from "./pricing.ts";
import { type AIProvider, AIProviderError, type TokenUsage, ZERO_USAGE } from "./types.ts";
import type { UseCase } from "./use-cases.ts";

export type Tier = "free" | "paid";

export interface AICallRecord {
  userId: string | null;
  tier: Tier;
  useCase: string;
  provider: string;
  model: string;
  usage: TokenUsage;
  costUSD: number;
  latencyMs: number;
  success: boolean;
  promptVersion: string;
}

export interface AIRuntime {
  /** Primary and optional fallback provider for a use case. */
  providers(useCase: UseCase<unknown, unknown>): { primary: AIProvider; fallback?: AIProvider };
  prices: PriceTable;
  log(record: AICallRecord): Promise<void>;
  timeoutMs: number;
  /** Clock for latency. Injected in tests. */
  now(): number;
}

export interface AICallContext {
  /** Null only for calls not made for a learner (none yet). */
  userId: string | null;
  tier: Tier;
}

export interface StructuredOutcome<T> {
  data: T;
  provider: string;
  model: string;
  promptVersion: string;
  costUSD: number;
  latencyMs: number;
}

export const DEFAULT_TIMEOUT_MS = 8_000;

export async function runStructured<Input, Output>(
  rt: AIRuntime,
  useCase: UseCase<Input, Output>,
  input: Input,
  ctx: AICallContext,
): Promise<StructuredOutcome<Output>> {
  // Input caps are checked before any provider is called (and before any Spark could be spent).
  const user = useCase.buildUser(input);
  const { primary, fallback } = rt.providers(useCase as UseCase<unknown, unknown>);

  let provider = primary;
  let retried = false;
  let lastKind: AIProviderError["kind"] = "unavailable";

  while (true) {
    try {
      return await attempt(rt, useCase, provider, user, ctx);
    } catch (err) {
      lastKind = err instanceof AIProviderError ? err.kind : "unavailable";
      if (lastKind === "refused" || provider !== primary) break;
      if (lastKind === "invalid_output" && !retried) {
        retried = true;
        continue;
      }
      if (!fallback) break;
      provider = fallback;
    }
  }

  if (lastKind === "refused") {
    throw new ApiError("AI_INVALID_OUTPUT", "The AI could not answer that. Try rewording it.", { reason: "refused" });
  }
  if (lastKind === "invalid_output") {
    throw new ApiError("AI_INVALID_OUTPUT", "The AI gave an answer we could not use. No Sparks were spent.");
  }
  throw new ApiError("AI_UNAVAILABLE", "The AI is resting. Try again in a moment. No Sparks were spent.");
}

async function attempt<Input, Output>(
  rt: AIRuntime,
  useCase: UseCase<Input, Output>,
  provider: AIProvider,
  user: string,
  ctx: AICallContext,
): Promise<StructuredOutcome<Output>> {
  const started = rt.now();
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(new Error("timeout")), rt.timeoutMs);
  let usage: TokenUsage = ZERO_USAGE;
  let success = false;
  try {
    const raw = await provider.generateStructured({
      system: useCase.prompt.system,
      user,
      schema: useCase.jsonSchema,
      maxTokens: useCase.maxTokens,
      signal: controller.signal,
    });
    usage = raw.usage;
    const parsed = useCase.output.safeParse(raw.json);
    if (!parsed.success) {
      throw new AIProviderError("invalid_output", "The reply did not match the schema.", usage);
    }
    success = true;
    const latencyMs = Math.max(0, Math.round(rt.now() - started));
    return {
      data: parsed.data,
      provider: provider.name,
      model: provider.model,
      promptVersion: useCase.prompt.version,
      costUSD: priced(rt, provider.model, usage),
      latencyMs,
    };
  } catch (err) {
    if (err instanceof AIProviderError && err.usage) usage = err.usage;
    if (controller.signal.aborted && !(err instanceof AIProviderError && err.kind !== "unavailable")) {
      throw new AIProviderError("unavailable", `${provider.name} took longer than ${rt.timeoutMs} ms.`, usage);
    }
    throw err;
  } finally {
    clearTimeout(timer);
    const latencyMs = Math.max(0, Math.round(rt.now() - started));
    await safeLog(rt, {
      userId: ctx.userId,
      tier: ctx.tier,
      useCase: useCase.id,
      provider: provider.name,
      model: provider.model,
      usage,
      costUSD: priced(rt, provider.model, usage),
      latencyMs,
      success,
      promptVersion: useCase.prompt.version,
    });
  }
}

/** A missing price must not break a learner's call; it is logged loudly and costed at 0. */
function priced(rt: AIRuntime, model: string, usage: TokenUsage): number {
  try {
    return costUSD(rt.prices, model, usage);
  } catch (err) {
    console.error(JSON.stringify({ level: "error", message: err instanceof Error ? err.message : String(err) }));
    return 0;
  }
}

/** Logging never fails the learner's request. */
async function safeLog(rt: AIRuntime, record: AICallRecord): Promise<void> {
  try {
    await rt.log(record);
  } catch (err) {
    console.error(JSON.stringify({
      level: "error",
      message: `ai_calls insert failed: ${err instanceof Error ? err.message : String(err)}`,
    }));
  }
}
