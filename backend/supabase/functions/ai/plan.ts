// The plan AI (docs/06-ai-system.md, Plan AI). The model proposes changes to a learner's plan; this
// keeps only ids that exist in the pool and fit the plan, within the limits of docs/04-curriculum.md.
// The app applies them with its own rules (prerequisites, at least one required lesson per unit).
import { type AIRuntime, runStructured, type Tier } from "../_shared/ai/run.ts";
import { PLAN, type PlanOutput } from "../_shared/ai/use-cases.ts";
import { bundledPlanCatalog, type PlanCatalog } from "../_shared/plan-catalog.ts";
import type { LearningPlan, PlanChanges, PlanRequest, PlanResponse } from "../_shared/schemas/plan.ts";

/** Part of setting up the app, so it costs no Sparks. The AI limits and spend caps still apply. */
export const PLAN_SPARK_COST = 0;

const LIMITS = {
  onboarding: { units: 2, lessons: 5, canRemove: false, maxOptionalLevel: 2 },
  chat: { units: 5, lessons: 10, canRemove: true, maxOptionalLevel: 3 },
} as const;

export function allowedChanges(
  out: PlanOutput,
  plan: LearningPlan,
  mode: PlanRequest["mode"],
  catalog: PlanCatalog,
): PlanChanges {
  const limits = LIMITS[mode];
  const unitIds = new Set(catalog.units.map((u) => u.id));
  const levels = new Map(catalog.units.flatMap((u) => u.lessons.map((l) => [l.id, l.level] as const)));
  const inPlan = new Set(plan.units.map((u) => u.unitId));
  const optional = new Set(plan.units.flatMap((u) => u.optionalLessonIds));
  const pick = (ids: string[], max: number, ok: (id: string) => boolean) => [...new Set(ids)].filter(ok).slice(0, max);

  const addUnitIds = pick(out.addUnitIds, limits.units, (id) => unitIds.has(id) && !inPlan.has(id));
  const removeUnitIds = limits.canRemove ? pick(out.removeUnitIds, limits.units, (id) => inPlan.has(id)) : [];
  const after = new Set([...inPlan, ...addUnitIds].filter((id) => !removeUnitIds.includes(id)));
  const firstUnitIds = pick(out.firstUnitIds, limits.units, (id) => after.has(id));
  const requiredLessonIds = pick(out.requiredLessonIds, limits.lessons, (id) => optional.has(id));
  const optionalLessonIds = pick(
    out.optionalLessonIds,
    limits.lessons - requiredLessonIds.length,
    (id) =>
      (levels.get(id) ?? Infinity) <= limits.maxOptionalLevel && !optional.has(id) && !requiredLessonIds.includes(id),
  );
  return { addUnitIds, removeUnitIds, firstUnitIds, optionalLessonIds, requiredLessonIds };
}

/** Learner-facing copy has no em dashes (CLAUDE.md, rule 4), whatever the model writes. */
export function cleanReply(text: string): string {
  return text.replaceAll(/\s*\u2014\s*/g, ", ").trim();
}

export async function runPlan(
  ai: AIRuntime,
  request: PlanRequest,
  ctx: { userId: string; tier: Tier },
): Promise<Omit<PlanResponse, "sparksRemaining">> {
  const out = await runStructured(ai, PLAN, request, ctx);
  const changes = allowedChanges(out.data, request.plan, request.mode, bundledPlanCatalog());
  const reply = request.mode === "chat" ? cleanReply(out.data.reply) || "What would you like to learn?" : null;
  return { reply, changes, promptVersion: out.promptVersion };
}
