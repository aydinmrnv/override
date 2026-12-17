import type { AuthUser } from "../_shared/auth.ts";
import { ApiError, errorResponse, jsonResponse } from "../_shared/errors.ts";
import { type GateDeps, withAIGate } from "../_shared/ai/gate.ts";
import type { AIRuntime } from "../_shared/ai/run.ts";
import type { LiveCatalog } from "../_shared/live-content.ts";
import { PromptDuelRequestSchema, PromptDuelResponseSchema } from "../_shared/schemas/ai.ts";
import { checkPrompt, PROMPT_DUEL_SPARK_COST, runPromptDuel } from "./prompt-duel.ts";

export interface AIDeps {
  authenticate(req: Request): Promise<AuthUser>;
  catalog: LiveCatalog;
  /** Built lazily so a missing provider key fails the request, not the import. */
  runtime(): AIRuntime;
  gate(): GateDeps;
}

/** `/ai` endpoint group. Routes: POST /ai/prompt-duel. Teach It Back and Explain follow (#73, #74). */
export function createAIHandler(deps: AIDeps): (req: Request) => Promise<Response> {
  return async (req: Request): Promise<Response> => {
    try {
      const path = new URL(req.url).pathname.replace(/\/+$/, "");
      if (!path.endsWith("/ai/prompt-duel")) throw new ApiError("NOT_FOUND", "Not found.");
      if (req.method !== "POST") throw new ApiError("NOT_FOUND", "Not found.", { method: req.method }, 405);
      const user = await deps.authenticate(req);

      const body = PromptDuelRequestSchema.safeParse(await req.json().catch(() => null));
      if (!body.success) {
        throw new ApiError("VALIDATION_ERROR", "Invalid request.", {
          issues: body.error.issues.map((i) => `${i.path.join(".")}: ${i.message}`),
        });
      }
      const goal = deps.catalog.promptDuelGoal(body.data.goalId);
      if (!goal) throw new ApiError("NOT_FOUND", "This exercise is not available.", { goalId: body.data.goalId });
      // Caps are checked before the gate, so an over-long prompt is never counted or charged.
      const prompt = checkPrompt(goal, body.data.prompt);

      const gated = await withAIGate(
        deps.gate(),
        {
          userId: user.id,
          useCase: "prompt_duel",
          cost: PROMPT_DUEL_SPARK_COST,
          reason: "spend_prompt_duel",
          refId: goal.id,
        },
        (tier) => runPromptDuel(deps.runtime(), goal, prompt, { userId: user.id, tier }),
      );

      const parsed = PromptDuelResponseSchema.safeParse({ ...gated.data, sparksRemaining: gated.balance });
      if (!parsed.success) throw new Error(`/ai/prompt-duel produced an invalid response: ${parsed.error.message}`);
      return jsonResponse(parsed.data);
    } catch (err) {
      return errorResponse(err);
    }
  };
}
