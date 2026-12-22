import { z } from "npm:zod@3.25.76";
import { LearningPlanSchema } from "./plan.ts";

// GET /me response. JSON is camelCase (docs/12-data-models.md).
// The iOS app mirrors this as a Codable struct.

export const ProfileSchema = z.object({
  id: z.string().uuid(),
  displayName: z.string().nullable(),
  experienceLevel: z.string().nullable(),
  goal: z.string().nullable(),
  dailyGoalMinutes: z.number().int().nullable(),
  timezone: z.string(),
  /** Local time "HH:MM", or null until set. */
  reminderTime: z.string().regex(/^\d{2}:\d{2}$/).nullable(),
  reminderAuto: z.boolean(),
  /** True for guests (anonymous sessions). */
  isGuest: z.boolean(),
  createdAt: z.string(),
  /** The learner's tailored plan, or null when they have none. */
  learningPlan: LearningPlanSchema.nullable(),
}).strict();

export const StreakSchema = z.object({
  current: z.number().int().nonnegative(),
  longest: z.number().int().nonnegative(),
  /** "YYYY-MM-DD" in the learner's timezone, or null before the first active day. */
  lastActiveDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).nullable(),
  freezes: z.number().int().nonnegative(),
}).strict();

export const EntitlementSchema = z.object({
  isPaid: z.boolean(),
  plan: z.enum(["free", "subscription", "lifetime"]),
  expiresAt: z.string().nullable(),
}).strict();

export const MeResponseSchema = z.object({
  profile: ProfileSchema,
  streak: StreakSchema,
  xp: z.object({ total: z.number().int() }).strict(),
  entitlement: EntitlementSchema,
  sparks: z.object({ balance: z.number().int() }).strict(),
}).strict();

export type MeResponse = z.infer<typeof MeResponseSchema>;

/** GET /me takes no query parameters. Unknown fields are rejected. */
export const MeQuerySchema = z.object({}).strict();

/**
 * DELETE /me body. `appleAuthorizationCode` comes from a fresh Sign in with Apple prompt
 * (docs/19-screens.md, S45): the server trades it for a refresh token and revokes it, as
 * Apple requires. Guests and learners who cancel the prompt send `{}`.
 */
export const DeleteMeBodySchema = z.object({
  appleAuthorizationCode: z.string().min(1).max(2048).optional(),
}).strict();

export type DeleteMeBody = z.infer<typeof DeleteMeBodySchema>;

export const DeleteMeResponseSchema = z.object({
  deleted: z.literal(true),
  /** True when the Sign in with Apple token was revoked. False for guests or when revocation failed. */
  appleTokenRevoked: z.boolean(),
}).strict();

export type DeleteMeResponse = z.infer<typeof DeleteMeResponseSchema>;

/** Values for `experienceLevel` after the pivot: how often the learner uses AI (docs/13-backend-api.md). */
export const AI_FREQUENCIES = ["daily", "weekly", "sometimes", "rarely"] as const;
/** Values for `goal`: what the learner uses AI for most. */
export const AI_GOALS = ["work", "school", "writing", "coding", "everyday"] as const;

function isTimeZone(value: string): boolean {
  try {
    new Intl.DateTimeFormat("en-US", { timeZone: value });
    return true;
  } catch {
    return false;
  }
}

/**
 * PATCH /me body (issue #211): the onboarding answers and settings the app keeps in sync.
 * Every field is optional, at least one is required, and unknown fields are rejected.
 * `null` clears an answer.
 */
export const PatchMeBodySchema = z.object({
  experienceLevel: z.enum(AI_FREQUENCIES).nullable().optional(),
  goal: z.enum(AI_GOALS).nullable().optional(),
  dailyGoalMinutes: z.number().int().min(1).max(240).nullable().optional(),
  timezone: z.string().min(1).max(64).refine(isTimeZone, "timezone must be an IANA time zone").optional(),
  reminderTime: z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/, "reminderTime must be HH:MM").nullable().optional(),
  reminderAuto: z.boolean().optional(),
  learningPlan: LearningPlanSchema.nullable().optional(),
}).strict().refine((body) => Object.keys(body).length > 0, "Send at least one field.");

export type PatchMeBody = z.infer<typeof PatchMeBodySchema>;
