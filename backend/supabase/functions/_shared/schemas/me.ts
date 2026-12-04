import { z } from "npm:zod@3.25.76";

// GET /me response and PATCH /me body. JSON is camelCase (docs/12-data-models.md).
// The iOS app mirrors these as Codable structs.

// Setup answers and learner profile (docs/12-data-models.md).
export const ShippedLevelSchema = z.enum(["never", "prototype", "realUsers"]);
export const GitLevelSchema = z.enum(["neverHeard", "aiDoesIt", "usesIt"]);
export const AiToolSchema = z.enum(["chat", "appBuilder", "aiEditor", "terminalAgent"]);
export const BuildGoalSchema = z.enum(["website", "mobileApp", "workTool", "product"]);
export const LearnerProfileSchema = z.enum(["starter", "builder", "shipper"]);
export const ToolFamilySchema = z.enum(["appBuilder", "editorAndTerminal"]);

/** 1 to 4 unique tools, or exactly `["none"]`. */
export const AiToolsSchema = z.union([
  z.tuple([z.literal("none")]),
  z.array(AiToolSchema).min(1).max(4).refine((tools) => new Set(tools).size === tools.length, {
    message: "aiTools must not repeat a value.",
  }),
]);

/** Local time "HH:MM" (00:00 to 23:59). */
export const HourMinuteSchema = z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/);

export const ProfileSchema = z.object({
  id: z.string().uuid(),
  displayName: z.string().nullable(),
  dailyGoalMinutes: z.number().int().nullable(),
  timezone: z.string(),
  /** Local time "HH:MM", or null until set. */
  reminderTime: HourMinuteSchema.nullable(),
  reminderAuto: z.boolean(),
  /** True for guests (anonymous sessions). */
  isGuest: z.boolean(),
  createdAt: z.string(),
  // Setup answers: all null until setup is done.
  shippedLevel: ShippedLevelSchema.nullable(),
  gitLevel: GitLevelSchema.nullable(),
  aiTools: AiToolsSchema.nullable(),
  buildGoal: BuildGoalSchema.nullable(),
  learnerProfile: LearnerProfileSchema.nullable(),
  toolFamily: ToolFamilySchema.nullable(),
  setupCompletedAt: z.string().nullable(),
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

/** The six setup fields that are sent together or not at all. */
export const SETUP_FIELDS = [
  "shippedLevel",
  "gitLevel",
  "aiTools",
  "buildGoal",
  "learnerProfile",
  "toolFamily",
] as const;

function isValidTimeZone(tz: string): boolean {
  try {
    new Intl.DateTimeFormat("en-US", { timeZone: tz });
    return true;
  } catch {
    return false;
  }
}

/**
 * PATCH /me body (docs/13-backend-api.md): every field optional, at least one
 * required, unknown fields rejected, setup fields all or none.
 */
export const MePatchSchema = z.object({
  shippedLevel: ShippedLevelSchema.optional(),
  gitLevel: GitLevelSchema.optional(),
  aiTools: AiToolsSchema.optional(),
  buildGoal: BuildGoalSchema.optional(),
  learnerProfile: LearnerProfileSchema.optional(),
  toolFamily: ToolFamilySchema.optional(),
  dailyGoalMinutes: z.number().int().min(1).max(240).optional(),
  timezone: z.string().min(1).max(64).refine(isValidTimeZone, { message: "Unknown timezone." }).optional(),
  reminderTime: HourMinuteSchema.optional(),
  reminderAuto: z.boolean().optional(),
}).strict().superRefine((body, ctx) => {
  if (Object.keys(body).length === 0) {
    ctx.addIssue({ code: z.ZodIssueCode.custom, message: "Send at least one field." });
  }
  const present = SETUP_FIELDS.filter((field) => body[field] !== undefined);
  if (present.length > 0 && present.length < SETUP_FIELDS.length) {
    ctx.addIssue({
      code: z.ZodIssueCode.custom,
      message: "Send all six setup answers together.",
      path: SETUP_FIELDS.filter((field) => body[field] === undefined),
    });
  }
});

export type MePatch = z.infer<typeof MePatchSchema>;
