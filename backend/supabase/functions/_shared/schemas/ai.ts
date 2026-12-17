import { z } from "npm:zod@3.25.76";

// POST /ai/prompt-duel (docs/13-backend-api.md, docs/12-data-models.md PromptDuelResponse). JSON is camelCase.

export const PromptDuelRequestSchema = z.object({
  goalId: z.string().min(1).max(100),
  prompt: z.string().max(2000),
  // Kept from the original API shape; prompting goals do not use it.
  language: z.string().max(20).optional(),
}).strict();
export type PromptDuelRequest = z.infer<typeof PromptDuelRequestSchema>;

export const PromptDuelResponseSchema = z.object({
  answer: z.string().min(1),
  requirementResults: z.array(z.object({ id: z.string(), label: z.string(), passed: z.boolean() }).strict()).min(1),
  /** Advisory 1 to 5. Null when the scoring call failed; the answer and checks still count. */
  promptScore: z.number().int().min(1).max(5).nullable(),
  missingIdeas: z.array(z.string()),
  betterPrompt: z.string().nullable(),
  promptVersion: z.string(),
  sparksRemaining: z.number().int().min(0),
}).strict();
export type PromptDuelResponse = z.infer<typeof PromptDuelResponseSchema>;
