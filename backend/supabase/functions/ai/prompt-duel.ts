// Prompt Duel (docs/05-exercise-types.md, tier B plus advisory tier C):
//   1. A literal assistant answers the learner's prompt with the goal's stored source.
//   2. The goal's stored requirement checks run on that answer in code (tier B).
//   3. In parallel, the prompt is scored against the stored rubric (tier C, advice only).
// Both calls cost 1 Spark together, charged by the gate only if the answer succeeds.
import { runChecks } from "../_shared/checks.ts";
import { ApiError } from "../_shared/errors.ts";
import { type AIRuntime, runStructured, type Tier } from "../_shared/ai/run.ts";
import { capped, PROMPT_DUEL, PROMPT_SCORE, promptScore } from "../_shared/ai/use-cases.ts";
import { type PromptDuelGoal, rubricItems, sourceText } from "../_shared/live-content.ts";
import type { PromptDuelResponse } from "../_shared/schemas/ai.ts";

export const PROMPT_DUEL_SPARK_COST = 1;

export type PromptDuelResult = Omit<PromptDuelResponse, "sparksRemaining">;

/** Checks the learner's prompt against the goal's own cap (at most 400) before anything is spent. */
export function checkPrompt(goal: PromptDuelGoal, prompt: string): string {
  return capped("prompt", prompt, goal.maxPromptChars);
}

export async function runPromptDuel(
  ai: AIRuntime,
  goal: PromptDuelGoal,
  prompt: string,
  ctx: { userId: string; tier: Tier },
): Promise<PromptDuelResult> {
  const rubric = rubricItems(goal);
  const [answer, score] = await Promise.allSettled([
    runStructured(ai, PROMPT_DUEL, { prompt, source: sourceText(goal) }, ctx),
    runStructured(ai, PROMPT_SCORE, { goal: goal.goal, rubric, prompt }, ctx),
  ]);
  if (answer.status === "rejected") throw answer.reason;

  const text = answer.value.data.answer;
  const result: PromptDuelResult = {
    answer: text,
    requirementResults: runChecks(goal.requirements, text),
    promptScore: null,
    missingIdeas: [],
    betterPrompt: null,
    promptVersion: answer.value.promptVersion,
  };
  if (score.status === "fulfilled") {
    const present = new Set(score.value.data.items.filter((i) => i.present).map((i) => i.id));
    result.promptScore = promptScore(rubric.map((r) => r.id), score.value.data);
    result.missingIdeas = rubric.filter((r) => !present.has(r.id)).map((r) => r.text);
    result.betterPrompt = score.value.data.betterPrompt;
  } else if (!(score.reason instanceof ApiError)) {
    throw score.reason;
  }
  return result;
}
