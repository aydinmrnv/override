// Teach It Back and Explain steps (docs/05-exercise-types.md, tier C).
// The model only marks each stored key idea present or missing and lists stated misconceptions;
// pass, partial, or fail is computed in code (teachBackResult). Never costs a heart.
import { type AIRuntime, runStructured, type Tier } from "../_shared/ai/run.ts";
import {
  capped,
  type TeachBackInput,
  type TeachBackOutput,
  teachBackResult,
  type UseCase,
} from "../_shared/ai/use-cases.ts";
import type { RubricItem } from "../_shared/live-content.ts";
import type { TeachItBackResponse } from "../_shared/schemas/ai.ts";

export const TEACH_BACK_SPARK_COST = 1;
export const EXPLAIN_SPARK_COST = 1;
export const MAX_ANSWER_CHARS = 300;

export type TeachBackResult = Omit<TeachItBackResponse, "sparksRemaining">;

export function checkAnswer(answer: string): string {
  return capped("answer", answer, MAX_ANSWER_CHARS);
}

const ids = (prefix: string, texts: string[]) => texts.map((text, i) => ({ id: `${prefix}${i + 1}`, text }));

export async function runRubric(
  ai: AIRuntime,
  useCase: UseCase<TeachBackInput, TeachBackOutput>,
  item: RubricItem,
  answer: string,
  ctx: { userId: string; tier: Tier },
): Promise<TeachBackResult> {
  const keyIdeas = ids("k", item.keyIdeas);
  const misconceptions = ids("m", item.misconceptions);
  const question = item.context ? `${item.question}\n\n${item.context}` : item.question;
  const out = await runStructured(ai, useCase, {
    question,
    reference: item.referenceExplanation,
    keyIdeas,
    misconceptions,
    answer,
  }, ctx);
  const { result, missing } = teachBackResult(
    keyIdeas.map((k) => k.id),
    misconceptions.map((m) => m.id),
    out.data,
  );
  const firstMissing = keyIdeas.find((k) => k.id === missing[0]);
  return {
    result,
    missingIdea: result === "pass" ? null : firstMissing?.text ?? null,
    correction: out.data.feedback,
    referenceExplanation: result === "pass" ? null : item.referenceExplanation,
    promptVersion: out.promptVersion,
  };
}
