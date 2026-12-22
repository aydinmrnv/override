// The live AI use cases: prompt, output schema, token and input limits. One place to tune cost.
// Input caps from docs/06-ai-system.md (Safety and abuse): prompts 400 chars, explanations 300.

import { z } from "npm:zod@3.25.76";
import { ApiError } from "../errors.ts";
import type { JSONSchema } from "./types.ts";
import { PROMPT_DUEL_V2 } from "./prompts/prompt-duel.v2.ts";
import { PROMPT_SCORE_V1 } from "./prompts/prompt-score.v1.ts";
import { TEACH_BACK_V2 } from "./prompts/teach-back.v2.ts";
import { PLAN_V1_RULES } from "./prompts/plan.v1.ts";
import { bundledPlanCatalog, catalogText } from "../plan-catalog.ts";
import { MAX_PLAN_MESSAGE_CHARS, PlanChangesSchema, type PlanRequest } from "../schemas/plan.ts";

export interface PromptVersion {
  id: string;
  version: string;
  system: string;
}

export interface UseCase<Input, Output> {
  /** Stored in ai_calls.use_case. */
  id: string;
  prompt: PromptVersion;
  /** Secret that overrides the primary model for this use case (docs/06: PROMPT_DUEL_MODEL, GRADER_MODEL). */
  modelEnv: string;
  maxTokens: number;
  /** JSON schema sent to the provider. Kept to features every provider supports. */
  jsonSchema: JSONSchema;
  /** Strict validation of the provider's JSON. Anything that fails is invalid output. */
  output: z.ZodType<Output>;
  /** Builds the user message. Throws VALIDATION_ERROR when learner text is over the cap. */
  buildUser(input: Input): string;
}

/** Rejects learner text over the cap instead of silently cutting it. */
export function capped(field: string, value: string, max: number): string {
  const trimmed = value.trim();
  if (trimmed.length === 0) {
    throw new ApiError("VALIDATION_ERROR", "Write something first.", { field });
  }
  if ([...trimmed].length > max) {
    throw new ApiError("VALIDATION_ERROR", `Keep it under ${max} characters.`, { field, max });
  }
  return trimmed;
}

/** Learner text goes inside a tag; a closing tag inside it would end the block early. */
export function tag(name: string, value: string): string {
  const safe = value.replaceAll(/<\/?\s*[a-z_]+\s*>/gi, (m) => m.replaceAll("<", "‹").replaceAll(">", "›"));
  return `<${name}>\n${safe}\n</${name}>`;
}

const idList = (items: Array<{ id: string; text: string }>) => items.map((i) => `- ${i.id}: ${i.text}`).join("\n");

// ---------------------------------------------------------------------------
// Prompt Duel answer (tier B)
// ---------------------------------------------------------------------------

export interface PromptDuelInput {
  prompt: string;
  /** Source material stored with the exercise, if the task needs it. */
  source?: string;
}

export const PromptDuelOutput = z.object({ answer: z.string().min(1).max(2000) }).strict();
export type PromptDuelOutput = z.infer<typeof PromptDuelOutput>;

export const PROMPT_DUEL: UseCase<PromptDuelInput, PromptDuelOutput> = {
  id: "prompt_duel",
  prompt: PROMPT_DUEL_V2,
  modelEnv: "PROMPT_DUEL_MODEL",
  maxTokens: 300,
  jsonSchema: {
    type: "object",
    properties: { answer: { type: "string", description: "The assistant's answer to the prompt." } },
    required: ["answer"],
    additionalProperties: false,
  },
  output: PromptDuelOutput,
  buildUser: ({ prompt, source }) =>
    [source ? tag("source", source) : null, tag("prompt", capped("prompt", prompt, 400))]
      .filter(Boolean).join("\n\n"),
};

// ---------------------------------------------------------------------------
// Prompt score (tier C, advisory)
// ---------------------------------------------------------------------------

export interface PromptScoreInput {
  goal: string;
  /** Stored rubric: goal, audience, context, constraints, format, each with what "present" means here. */
  rubric: Array<{ id: string; text: string }>;
  prompt: string;
}

export const PromptScoreOutput = z.object({
  items: z.array(z.object({ id: z.string(), present: z.boolean() }).strict()).min(1).max(10),
  betterPrompt: z.string().min(1).max(600),
}).strict();
export type PromptScoreOutput = z.infer<typeof PromptScoreOutput>;

export const PROMPT_SCORE: UseCase<PromptScoreInput, PromptScoreOutput> = {
  id: "prompt_score",
  prompt: PROMPT_SCORE_V1,
  modelEnv: "GRADER_MODEL",
  maxTokens: 300,
  jsonSchema: {
    type: "object",
    properties: {
      items: {
        type: "array",
        items: {
          type: "object",
          properties: { id: { type: "string" }, present: { type: "boolean" } },
          required: ["id", "present"],
          additionalProperties: false,
        },
      },
      betterPrompt: { type: "string" },
    },
    required: ["items", "betterPrompt"],
    additionalProperties: false,
  },
  output: PromptScoreOutput,
  buildUser: ({ goal, rubric, prompt }) =>
    [tag("goal", goal), tag("rubric", idList(rubric)), tag("prompt", capped("prompt", prompt, 400))].join("\n\n"),
};

/**
 * docs/06: 1 plus the number of present items, capped at 5. Ids the rubric does not have are
 * ignored and missing ids count as missing, so a model reply cannot raise the score.
 */
export function promptScore(rubricIds: string[], result: PromptScoreOutput): number {
  const present = new Set(result.items.filter((i) => i.present).map((i) => i.id));
  return Math.min(5, 1 + rubricIds.filter((id) => present.has(id)).length);
}

// ---------------------------------------------------------------------------
// Teach It Back and Explain steps (tier C)
// ---------------------------------------------------------------------------

export interface TeachBackInput {
  question: string;
  reference: string;
  keyIdeas: Array<{ id: string; text: string }>;
  misconceptions: Array<{ id: string; text: string }>;
  answer: string;
}

export const TeachBackOutput = z.object({
  keyIdeas: z.array(z.object({ id: z.string(), present: z.boolean() }).strict()).max(10),
  misconceptions: z.array(z.string()).max(10),
  feedback: z.string().min(1).max(300),
}).strict();
export type TeachBackOutput = z.infer<typeof TeachBackOutput>;

export const TEACH_BACK: UseCase<TeachBackInput, TeachBackOutput> = {
  id: "teach_back",
  prompt: TEACH_BACK_V2,
  modelEnv: "GRADER_MODEL",
  maxTokens: 250,
  jsonSchema: {
    type: "object",
    properties: {
      keyIdeas: {
        type: "array",
        items: {
          type: "object",
          properties: { id: { type: "string" }, present: { type: "boolean" } },
          required: ["id", "present"],
          additionalProperties: false,
        },
      },
      misconceptions: { type: "array", items: { type: "string" } },
      feedback: { type: "string" },
    },
    required: ["keyIdeas", "misconceptions", "feedback"],
    additionalProperties: false,
  },
  output: TeachBackOutput,
  buildUser: ({ question, reference, keyIdeas, misconceptions, answer }) =>
    [
      tag("question", question),
      tag("reference", reference),
      tag("key_ideas", idList(keyIdeas)),
      tag("misconceptions", misconceptions.length ? idList(misconceptions) : "(none)"),
      tag("answer", capped("answer", answer, 300)),
    ].join("\n\n"),
};

/** Explain steps (Spot the Hallucination: Explain) use the same grader and key. */
export const EXPLAIN: UseCase<TeachBackInput, TeachBackOutput> = { ...TEACH_BACK, id: "explain" };

export type RubricResult = "pass" | "partial" | "fail";

/**
 * docs/06 grader rules, applied in code: pass when every key idea is present, partial when some
 * are, fail when none are or a listed misconception is stated. Unknown ids are ignored.
 */
export function teachBackResult(
  keyIdeaIds: string[],
  misconceptionIds: string[],
  result: TeachBackOutput,
): { result: RubricResult; missing: string[] } {
  const present = new Set(result.keyIdeas.filter((k) => k.present).map((k) => k.id));
  const missing = keyIdeaIds.filter((id) => !present.has(id));
  const statedMisconception = result.misconceptions.some((id) => misconceptionIds.includes(id));
  if (statedMisconception || (keyIdeaIds.length > 0 && missing.length === keyIdeaIds.length)) {
    return { result: "fail", missing };
  }
  return { result: missing.length === 0 ? "pass" : "partial", missing };
}

// ---------------------------------------------------------------------------
// Plan AI (picks changes to a learner's plan, never grades)
// ---------------------------------------------------------------------------

export const PlanOutput = PlanChangesSchema.extend({ reply: z.string().max(600) }).strict();
export type PlanOutput = z.infer<typeof PlanOutput>;

const PLAN_LISTS = ["addUnitIds", "removeUnitIds", "firstUnitIds", "optionalLessonIds", "requiredLessonIds"] as const;

export const PLAN: UseCase<PlanRequest, PlanOutput> = {
  id: "plan",
  prompt: { id: "plan", version: "plan.v1", system: PLAN_V1_RULES + catalogText(bundledPlanCatalog()) },
  modelEnv: "PLAN_MODEL",
  // Room for the most changes the chat may propose plus the reply.
  maxTokens: 400,
  jsonSchema: {
    type: "object",
    properties: {
      ...Object.fromEntries(PLAN_LISTS.map((name) => [name, { type: "array", items: { type: "string" } }])),
      reply: { type: "string" },
    },
    required: [...PLAN_LISTS, "reply"],
    additionalProperties: false,
  },
  output: PlanOutput,
  buildUser: ({ mode, plan, message, history }) => {
    const typed = message?.trim() ?? "";
    const units = plan.units.map((u, i) =>
      `${i + 1}. ${u.unitId}` + (u.optionalLessonIds.length ? ` (optional: ${u.optionalLessonIds.join(", ")})` : "")
    );
    return [
      tag("mode", mode),
      tag("answers", JSON.stringify(plan.answers)),
      tag("plan", units.join("\n") || "(empty)"),
      history?.length ? tag("history", history.map((h) => `${h.from}: ${h.text}`).join("\n")) : null,
      mode === "chat" || typed ? tag("message", capped("message", typed, MAX_PLAN_MESSAGE_CHARS)) : null,
    ].filter(Boolean).join("\n\n");
  },
};
