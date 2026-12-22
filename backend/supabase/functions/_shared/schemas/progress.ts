import { z } from "npm:zod@3.25.76";

// POST /progress/sync (docs/13-backend-api.md, issue #31). JSON is camelCase.

/** Most events one request may carry. The app sends a larger queue in several batches. */
export const MAX_SYNC_EVENTS = 200;

const id = z.string().min(1).max(100);
const base = {
  /** Client-generated, so a batch sent twice counts once. */
  clientEventId: z.string().uuid(),
  /** When it happened on the device. Future times are clamped to the server's now. */
  occurredAt: z.string().datetime({ offset: true }),
};

export const LessonCompleteEventSchema = z.object({
  kind: z.literal("lesson_complete"),
  ...base,
  lessonId: id,
  xp: z.number().int().min(0).max(500),
  accuracy: z.number().min(0).max(1).nullable().optional(),
  isReplay: z.boolean(),
}).strict();

export const ExerciseAttemptEventSchema = z.object({
  kind: z.literal("exercise_attempt"),
  ...base,
  exerciseId: id,
  type: z.string().min(1).max(40),
  correct: z.boolean(),
  timeMs: z.number().int().min(0).max(3_600_000).nullable().optional(),
}).strict();

export const SeenItemEventSchema = z.object({
  kind: z.literal("seen_item"),
  ...base,
  itemId: id,
}).strict();

/** XP earned outside a lesson (Daily Catch, Prompt Duel). Lesson XP rides on lesson_complete. */
export const XPEventSchema = z.object({
  kind: z.literal("xp"),
  ...base,
  amount: z.number().int().min(1).max(100),
  reason: z.string().regex(/^[a-z][a-z_]{0,39}$/),
}).strict();

export const ProgressEventSchema = z.discriminatedUnion("kind", [
  LessonCompleteEventSchema,
  ExerciseAttemptEventSchema,
  SeenItemEventSchema,
  XPEventSchema,
]);
export type ProgressEvent = z.infer<typeof ProgressEventSchema>;

export const SyncRequestSchema = z.object({
  events: z.array(ProgressEventSchema).min(1).max(MAX_SYNC_EVENTS),
}).strict().refine(
  (body) => new Set(body.events.map((e) => e.clientEventId)).size === body.events.length,
  { message: "clientEventId values must be unique within a batch." },
);
export type SyncRequest = z.infer<typeof SyncRequestSchema>;

export const SyncResponseSchema = z.object({
  /** Same shape as GET /me. `current` is 0 once the streak is broken and no freeze covers it. */
  streak: z.object({
    current: z.number().int().nonnegative(),
    longest: z.number().int().nonnegative(),
    lastActiveDate: z.string().nullable(),
    freezes: z.number().int().nonnegative(),
  }).strict(),
  xp: z.object({ total: z.number().int() }).strict(),
  sparks: z.object({ balance: z.number().int() }).strict(),
}).strict();
export type SyncResponse = z.infer<typeof SyncResponseSchema>;

/**
 * GET /progress response: what a new device needs to show the account's path (issue #299).
 * One entry per lesson, its latest completion. Checkpoints are lessons too.
 */
export const RestoreResponseSchema = z.object({
  lessons: z.array(
    z.object({
      lessonId: id,
      completedAt: z.string().datetime(),
      xp: z.number().int().nonnegative(),
      accuracy: z.number().min(0).max(1).nullable(),
    }).strict(),
  ),
  streak: SyncResponseSchema.shape.streak,
  xp: SyncResponseSchema.shape.xp,
  dailyGoalMinutes: z.number().int().nullable(),
}).strict();
export type RestoreResponse = z.infer<typeof RestoreResponseSchema>;

/** The row shape `sync_progress` takes (snake_case, one record per event). */
export function toSqlEvent(event: ProgressEvent): Record<string, unknown> {
  const common = { kind: event.kind, client_event_id: event.clientEventId, occurred_at: event.occurredAt };
  switch (event.kind) {
    case "lesson_complete":
      return {
        ...common,
        lesson_id: event.lessonId,
        xp: event.xp,
        accuracy: event.accuracy ?? null,
        is_replay: event.isReplay,
      };
    case "exercise_attempt":
      return {
        ...common,
        exercise_id: event.exerciseId,
        exercise_type: event.type,
        correct: event.correct,
        time_ms: event.timeMs ?? null,
      };
    case "seen_item":
      return { ...common, item_id: event.itemId };
    case "xp":
      return { ...common, amount: event.amount, reason: event.reason };
  }
}

/** Days between two "YYYY-MM-DD" dates (b minus a). */
function daysBetween(a: string, b: string): number {
  return Math.round((Date.parse(`${b}T00:00:00Z`) - Date.parse(`${a}T00:00:00Z`)) / 86_400_000);
}

/**
 * The streak to show today. The stored count only changes when a lesson syncs, so a
 * learner who stopped still has their old number stored: it shows as 0 once the missed
 * days are more than the freezes left (the next lesson then restarts it at 1).
 */
export function effectiveStreak(
  current: number,
  lastActiveDate: string | null,
  freezes: number,
  today: string,
): number {
  if (!lastActiveDate) return 0;
  const missed = daysBetween(lastActiveDate, today) - 1;
  return missed <= freezes ? current : 0;
}

/** POST /progress/merge-guest body: the access token of the guest the learner just left. */
export const MergeGuestRequestSchema = z.object({
  guestAccessToken: z.string().min(1).max(8192),
}).strict();

/** POST /progress/merge-guest response: how many lessons and how much XP moved. */
export const MergeGuestResponseSchema = z.object({
  merged: z.literal(true),
  lessons: z.number().int().nonnegative(),
  xp: z.number().int().nonnegative(),
}).strict();

export type MergeGuestResponse = z.infer<typeof MergeGuestResponseSchema>;
