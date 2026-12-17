import { z } from "npm:zod@3.25.76";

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
