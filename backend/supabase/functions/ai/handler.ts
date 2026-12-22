import type { AuthUser } from "../_shared/auth.ts";
import { ApiError, errorResponse, jsonResponse } from "../_shared/errors.ts";
import { type GateDeps, type GateRequest, withAIGate } from "../_shared/ai/gate.ts";
import type { AIRuntime, Tier } from "../_shared/ai/run.ts";
import { EXPLAIN, PLAN, TEACH_BACK } from "../_shared/ai/use-cases.ts";
import type { LiveCatalog } from "../_shared/live-content.ts";
import {
  ExplainRequestSchema,
  PromptDuelRequestSchema,
  PromptDuelResponseSchema,
  TeachItBackRequestSchema,
  TeachItBackResponseSchema,
} from "../_shared/schemas/ai.ts";
import { PLAN_SPARK_COST, runPlan } from "./plan.ts";
import { type PlanRequest, PlanRequestSchema, PlanResponseSchema } from "../_shared/schemas/plan.ts";
import { checkPrompt, PROMPT_DUEL_SPARK_COST, runPromptDuel } from "./prompt-duel.ts";
import { checkAnswer, EXPLAIN_SPARK_COST, runRubric, TEACH_BACK_SPARK_COST } from "./teach-back.ts";
import type { z } from "npm:zod@3.25.76";

export interface AIDeps {
  authenticate(req: Request): Promise<AuthUser>;
  catalog: LiveCatalog;
  /** Built lazily so a missing provider key fails the request, not the import. */
  runtime(): AIRuntime;
  gate(): GateDeps;
}

/** What a route resolves before the gate: lookups and input caps fail here, uncounted and free. */
interface Prepared<T> {
  gate: Omit<GateRequest, "userId">;
  work(ai: AIRuntime, ctx: { userId: string; tier: Tier }): Promise<T>;
}

interface Route<Body, T> {
  request: z.ZodType<Body>;
  response: z.ZodTypeAny;
  prepare(deps: AIDeps, body: Body): Prepared<T>;
}

interface AnyRoute {
  request: z.ZodTypeAny;
  response: z.ZodTypeAny;
  prepare(deps: AIDeps, body: unknown): Prepared<Record<string, unknown>>;
}

/** Keeps each route's own body type while letting the table hold them all. */
const route = <Body, T>(r: Route<Body, T>): AnyRoute => r as unknown as AnyRoute;

const ROUTES: Record<string, AnyRoute> = {
  "prompt-duel": route({
    request: PromptDuelRequestSchema,
    response: PromptDuelResponseSchema,
    prepare(deps, body: z.infer<typeof PromptDuelRequestSchema>) {
      const goal = deps.catalog.promptDuelGoal(body.goalId);
      if (!goal) throw new ApiError("NOT_FOUND", "This exercise is not available.", { goalId: body.goalId });
      const prompt = checkPrompt(goal, body.prompt);
      return {
        gate: { useCase: "prompt_duel", cost: PROMPT_DUEL_SPARK_COST, reason: "spend_prompt_duel", refId: goal.id },
        work: (ai, ctx) => runPromptDuel(ai, goal, prompt, ctx),
      };
    },
  }),
  "teach-back": route({
    request: TeachItBackRequestSchema,
    response: TeachItBackResponseSchema,
    prepare(deps, body: z.infer<typeof TeachItBackRequestSchema>) {
      const item = deps.catalog.teachItBack(body.exerciseId);
      if (!item) throw new ApiError("NOT_FOUND", "This exercise is not available.", { exerciseId: body.exerciseId });
      const answer = checkAnswer(body.answer);
      return {
        gate: { useCase: "teach_back", cost: TEACH_BACK_SPARK_COST, reason: "spend_teach_back", refId: item.id },
        work: (ai, ctx) => runRubric(ai, TEACH_BACK, item, answer, ctx),
      };
    },
  }),
  "explain-bug": route({
    request: ExplainRequestSchema,
    response: TeachItBackResponseSchema,
    prepare(deps, body: z.infer<typeof ExplainRequestSchema>) {
      // Graded only against the item's stored explanation and rubric, never the model's own idea.
      const item = deps.catalog.explain(body.itemId);
      if (!item) throw new ApiError("NOT_FOUND", "This exercise is not available.", { itemId: body.itemId });
      const answer = checkAnswer(body.answer);
      return {
        gate: { useCase: "explain", cost: EXPLAIN_SPARK_COST, reason: "spend_explain_bug", refId: item.id },
        work: (ai, ctx) => runRubric(ai, EXPLAIN, item, answer, ctx),
      };
    },
  }),
  "plan": route({
    request: PlanRequestSchema,
    response: PlanResponseSchema,
    prepare(_deps, body: PlanRequest) {
      // Too long or empty text fails here, before it counts toward a limit.
      PLAN.buildUser(body);
      return {
        gate: { useCase: "plan", cost: PLAN_SPARK_COST, reason: null, refId: null },
        work: (ai, ctx) => runPlan(ai, body, ctx),
      };
    },
  }),
};

/** `/ai` endpoint group: POST /ai/prompt-duel, /ai/teach-back, /ai/explain-bug, /ai/plan. */
export function createAIHandler(deps: AIDeps): (req: Request) => Promise<Response> {
  return async (req: Request): Promise<Response> => {
    try {
      const match = /\/ai\/([a-z-]+)$/.exec(new URL(req.url).pathname.replace(/\/+$/, ""));
      const name = match?.[1];
      const selected = name && Object.hasOwn(ROUTES, name) ? ROUTES[name] : undefined;
      if (!selected) throw new ApiError("NOT_FOUND", "Not found.");
      if (req.method !== "POST") throw new ApiError("NOT_FOUND", "Not found.", { method: req.method }, 405);
      const user = await deps.authenticate(req);

      const body = selected.request.safeParse(await req.json().catch(() => null));
      if (!body.success) {
        throw new ApiError("VALIDATION_ERROR", "Invalid request.", {
          issues: body.error.issues.map((i) => `${i.path.join(".")}: ${i.message}`),
        });
      }
      const prepared = selected.prepare(deps, body.data);
      const gated = await withAIGate(
        deps.gate(),
        { userId: user.id, ...prepared.gate },
        (tier) => prepared.work(deps.runtime(), { userId: user.id, tier }),
      );

      const parsed = selected.response.safeParse({ ...gated.data, sparksRemaining: gated.balance });
      if (!parsed.success) throw new Error(`/ai/${name} produced an invalid response: ${parsed.error.message}`);
      return jsonResponse(parsed.data);
    } catch (err) {
      return errorResponse(err);
    }
  };
}
