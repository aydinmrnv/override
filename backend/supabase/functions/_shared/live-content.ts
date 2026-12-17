// Live exercise definitions the backend grades against (docs/12-data-models.md, promptDuel goal).
// The learner's request names an id; the stored definition supplies the goal, the source, the
// requirement checks, and the rubric, so a client can never send its own key.
//
// Definitions live in _shared/content/live.json. Until the pipeline publishes live definitions
// (see open question 28 in docs/00-decisions.md), that file is authored by hand and every entry
// is validated here when the function starts.
import { z } from "npm:zod@3.25.76";
import { FixedCheckSchema } from "./checks.ts";
import live from "./content/live.json" with { type: "json" };

const text = z.string().trim().min(1);
const unique = (xs: string[]) => new Set(xs).size === xs.length;

export const PromptDuelGoalSchema = z.object({
  id: text,
  goal: text,
  source: z.array(z.object({ id: text, text, role: z.literal("source") }).strict()).optional(),
  maxPromptChars: z.number().int().min(1).max(400),
  chips: z.array(text).nullable(),
  requirements: z.array(FixedCheckSchema).min(1).max(8)
    .refine((rs) => unique(rs.map((r) => r.id)), "requirement ids must be unique"),
  rubric: z.object({ keyIdeas: z.array(text).min(1).max(8), version: text }).strict(),
  referencePrompt: text,
  weakPrompts: z.array(text),
  fallbackId: text,
}).strict()
  // docs/06: exercise sources are authored and capped at 1,500 characters.
  .refine((g) => (g.source ?? []).map((s) => s.text).join("\n").length <= 1500, "source is over 1,500 characters");
export type PromptDuelGoal = z.infer<typeof PromptDuelGoalSchema>;

/**
 * Teach It Back exercise (docs/12-data-models.md teachItBack). Spot the Hallucination Explain steps
 * use the same shape, with the item's stored explanation as `referenceExplanation`.
 */
export const RubricItemSchema = z.object({
  id: text,
  question: text,
  /** Optional context shown with the question (a prompt, an AI answer, or code), at most 1,500 characters. */
  context: z.string().max(1500).optional(),
  referenceExplanation: text,
  keyIdeas: z.array(text).min(1).max(6),
  misconceptions: z.array(text).max(6),
  fallbackId: text,
}).strict();
export type RubricItem = z.infer<typeof RubricItemSchema>;

export const LiveContentSchema = z.object({
  formatVersion: z.literal(1),
  promptDuel: z.array(PromptDuelGoalSchema),
  teachItBack: z.array(RubricItemSchema),
  /** Spot the Hallucination Explain steps, keyed by the hallucination item's id. */
  explain: z.array(RubricItemSchema),
}).strict()
  .refine((c) => unique(c.promptDuel.map((g) => g.id)), "promptDuel ids must be unique")
  .refine((c) => unique(c.teachItBack.map((g) => g.id)), "teachItBack ids must be unique")
  .refine((c) => unique(c.explain.map((g) => g.id)), "explain ids must be unique");
export type LiveContent = z.infer<typeof LiveContentSchema>;

export interface LiveCatalog {
  promptDuelGoal(id: string): PromptDuelGoal | undefined;
  teachItBack(id: string): RubricItem | undefined;
  explain(itemId: string): RubricItem | undefined;
}

export function catalogFrom(content: unknown): LiveCatalog {
  const parsed = LiveContentSchema.parse(content);
  const goals = new Map(parsed.promptDuel.map((g) => [g.id, g]));
  const teach = new Map(parsed.teachItBack.map((t) => [t.id, t]));
  const explain = new Map(parsed.explain.map((t) => [t.id, t]));
  return {
    promptDuelGoal: (id) => goals.get(id),
    teachItBack: (id) => teach.get(id),
    explain: (id) => explain.get(id),
  };
}

let bundled: LiveCatalog | undefined;
export function bundledCatalog(): LiveCatalog {
  bundled ??= catalogFrom(live);
  return bundled;
}

/** Rubric key ideas get stable ids by position: k1, k2, ... */
export const rubricItems = (g: PromptDuelGoal) => g.rubric.keyIdeas.map((text, i) => ({ id: `k${i + 1}`, text }));

export const sourceText = (g: PromptDuelGoal) => g.source?.map((s) => s.text).join("\n\n");
