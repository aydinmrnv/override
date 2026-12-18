import { z } from "npm:zod@3.25.76";

// /daily-bug endpoints: the Daily Catch (docs/13-backend-api.md). Paths keep the `daily-bug` name.
// JSON is camelCase. The iOS app mirrors these as Codable structs.

const DateSchema = z.string().regex(/^\d{4}-\d{2}-\d{2}$/);

export const DailyKindSchema = z.enum(["hallucination", "prompt"]);

export const DailyResultSchema = z.object({
  solved: z.boolean(),
  /** Null for a miss without a time. */
  timeMs: z.number().int().nonnegative().nullable(),
  /** "Top N%", 1 to 100. Null when not solved. */
  topPercent: z.number().int().min(1).max(100).nullable(),
}).strict();

export const DailyBugResponseSchema = z.object({
  date: DateSchema,
  number: z.number().int().positive(),
  kind: DailyKindSchema,
  itemId: z.string().min(1),
  /** The learner's result for this date, or null when not played yet. */
  result: DailyResultSchema.nullable(),
}).strict();
export type DailyBugResponse = z.infer<typeof DailyBugResponseSchema>;

/** Longest a run can take (one hour); anything slower is a client bug. */
export const MAX_TIME_MS = 3_600_000;

export const DailyResultRequestSchema = z.object({
  date: DateSchema,
  solved: z.boolean(),
  timeMs: z.number().int().nonnegative().max(MAX_TIME_MS).nullable(),
}).strict().refine((r) => !r.solved || r.timeMs !== null, { message: "A solved result needs timeMs." });
export type DailyResultRequest = z.infer<typeof DailyResultRequestSchema>;

export const DailyResultResponseSchema = z.object({
  date: DateSchema,
  number: z.number().int().positive(),
  kind: DailyKindSchema,
  solved: z.boolean(),
  timeMs: z.number().int().nonnegative().nullable(),
  topPercent: z.number().int().min(1).max(100).nullable(),
  /** True when this date already had a result: the first one is kept and returned. */
  alreadySubmitted: z.boolean(),
}).strict();
export type DailyResultResponse = z.infer<typeof DailyResultResponseSchema>;

export const DailyArchiveResponseSchema = z.object({
  /** Past days, newest first, at most 365. Today is not included. */
  entries: z.array(DailyBugResponseSchema).max(365),
}).strict();
export type DailyArchiveResponse = z.infer<typeof DailyArchiveResponseSchema>;

export const DailyQuerySchema = z.object({}).strict();
