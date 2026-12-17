import { z } from "npm:zod@3.25.76";

// GET /sparks and POST /sparks/claim-daily (docs/13-backend-api.md). JSON is camelCase.

export const SparkReasonSchema = z.enum([
  "daily_grant",
  "monthly_grant",
  "purchase",
  "referral_inviter",
  "referral_invitee",
  "streak_bonus",
  "unit_complete",
  "spend_pool",
  "spend_prompt_duel",
  "spend_teach_back",
  "spend_explain_bug",
  "spend_build",
  "refund",
  "admin_adjust",
]);

export const LedgerEntrySchema = z.object({
  id: z.string().uuid(),
  delta: z.number().int(),
  reason: SparkReasonSchema,
  refId: z.string().nullable(),
  createdAt: z.string(),
}).strict();

export const AllowanceSchema = z.object({
  /** daily for free learners, monthly for paid (subscription or lifetime). */
  kind: z.enum(["daily", "monthly"]),
  amount: z.number().int().positive(),
  /** Current period in the learner's timezone: "YYYY-MM-DD" or "YYYY-MM". */
  period: z.string(),
  claimed: z.boolean(),
}).strict();

export const SparksResponseSchema = z.object({
  balance: z.number().int(),
  allowance: AllowanceSchema,
  /** Most recent entries first, at most 50. */
  entries: z.array(LedgerEntrySchema).max(50),
}).strict();
export type SparksResponse = z.infer<typeof SparksResponseSchema>;

export const ClaimResponseSchema = z.object({
  /** Sparks added by this claim. 0 when already claimed or the allowance was full. */
  granted: z.number().int().nonnegative(),
  reason: z.enum(["daily_grant", "monthly_grant"]),
  period: z.string(),
  alreadyClaimed: z.boolean(),
  balance: z.number().int(),
}).strict();
export type ClaimResponse = z.infer<typeof ClaimResponseSchema>;

export const SparksQuerySchema = z.object({}).strict();
