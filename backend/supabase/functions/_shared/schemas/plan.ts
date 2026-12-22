import { z } from "npm:zod@3.25.76";

// A learner's plan (docs/12-data-models.md, Learning plan). The app builds it; the server stores it
// and checks its shape. Values match PlanAnswers.swift.

const id = z.string().regex(/^[a-z0-9-]{1,40}$/);

export const PLAN_TOPICS = [
  "web",
  "agents",
  "systemDesign",
  "data",
  "computerScience",
  "git",
  "operations",
  "security",
  "aiFeatures",
] as const;

export const PlanAnswersSchema = z.object({
  experience: z.enum(["nothingYet", "somethingSmall", "usedByOthers", "softwareJob"]),
  aiUse: z.enum(["notYet", "chat", "agent"]),
  goal: z.enum(["buildApp", "codeWithAgents", "designSystems", "learnFoundations"]),
  knownTopics: z.array(z.enum(PLAN_TOPICS)).max(PLAN_TOPICS.length),
}).strict();
export type PlanAnswers = z.infer<typeof PlanAnswersSchema>;

export const LearningPlanSchema = z.object({
  answers: PlanAnswersSchema,
  units: z.array(z.object({ unitId: id, optionalLessonIds: z.array(id).max(30) }).strict()).max(200)
    .refine((us) => new Set(us.map((u) => u.unitId)).size === us.length, "unit ids must be unique"),
}).strict();
export type LearningPlan = z.infer<typeof LearningPlanSchema>;

// POST /ai/plan (docs/13-backend-api.md).

export const MAX_PLAN_MESSAGE_CHARS = 300;

export const PlanRequestSchema = z.object({
  /** `onboarding`: adjust a new plan a little. `chat`: answer the learner and propose changes. */
  mode: z.enum(["onboarding", "chat"]),
  plan: LearningPlanSchema,
  /** What the learner typed. Required in `chat`, an optional note in `onboarding`. */
  message: z.string().max(2000).optional(),
  /** Earlier turns of this chat, oldest first. Nothing is stored on the server. */
  history: z.array(z.object({ from: z.enum(["learner", "ai"]), text: z.string().min(1).max(600) }).strict()).max(6)
    .optional(),
}).strict();
export type PlanRequest = z.infer<typeof PlanRequestSchema>;

/** Same fields as PlanChanges.swift. The app checks them again before it changes anything. */
export const PlanChangesSchema = z.object({
  addUnitIds: z.array(z.string()),
  removeUnitIds: z.array(z.string()),
  firstUnitIds: z.array(z.string()),
  optionalLessonIds: z.array(z.string()),
  requiredLessonIds: z.array(z.string()),
}).strict();
export type PlanChanges = z.infer<typeof PlanChangesSchema>;

export const PlanResponseSchema = z.object({
  /** One or two sentences for the learner. Null in `onboarding`. */
  reply: z.string().min(1).nullable(),
  changes: PlanChangesSchema,
  promptVersion: z.string(),
  sparksRemaining: z.number().int(),
}).strict();
export type PlanResponse = z.infer<typeof PlanResponseSchema>;
