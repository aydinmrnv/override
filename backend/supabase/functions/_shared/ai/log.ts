// Writes one ai_calls row per provider attempt (cost tracking, daily caps, monitoring).
import type { Db } from "../db.ts";
import type { AICallRecord } from "./run.ts";

export async function insertAICall(db: Db, r: AICallRecord): Promise<void> {
  const { error } = await db.from("ai_calls").insert({
    user_id: r.userId,
    tier: r.tier,
    use_case: r.useCase,
    provider: r.provider,
    model: r.model,
    input_tokens: r.usage.inputTokens,
    cached_input_tokens: r.usage.cachedTokens,
    output_tokens: r.usage.outputTokens,
    cost_usd: r.costUSD,
    latency_ms: r.latencyMs,
    success: r.success,
    prompt_version: r.promptVersion,
  });
  if (error) throw new Error(error.message);
}
