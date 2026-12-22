import { ApiError } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import type { Db } from "../_shared/db.ts";
import {
  effectiveStreak,
  type MergeGuestResponse,
  type RestoreResponse,
  type SyncRequest,
  type SyncResponse,
  toSqlEvent,
} from "../_shared/schemas/progress.ts";
import { localPeriod, safeTimeZone } from "../_shared/sparks.ts";

interface SyncRow {
  streak_current: number;
  streak_longest: number;
  last_active_date: string | null;
  freezes: number;
  xp_total: number;
  spark_balance: number;
}

/** Stores the batch and recomputes the streak in one transaction (`sync_progress`). */
export async function syncProgress(db: Db, user: AuthUser, body: SyncRequest, now = new Date()): Promise<SyncResponse> {
  const [profile, entitlement] = await Promise.all([
    db.from("profiles").select("timezone").eq("id", user.id).maybeSingle<{ timezone: string }>(),
    db.from("entitlements").select("is_paid").eq("user_id", user.id).maybeSingle<{ is_paid: boolean }>(),
  ]);
  if (profile.error) throw new Error(profile.error.message);
  if (entitlement.error) throw new Error(entitlement.error.message);
  if (!profile.data) throw new ApiError("NOT_FOUND", "Profile not found.");
  const timeZone = safeTimeZone(profile.data.timezone);

  const { data, error } = await db.rpc("sync_progress", {
    p_user_id: user.id,
    p_events: body.events.map(toSqlEvent),
    p_timezone: timeZone,
    p_is_paid: entitlement.data?.is_paid ?? false,
    p_now: now.toISOString(),
  }).single<SyncRow>();
  if (error || !data) throw new Error(error?.message ?? "sync_progress returned nothing");

  const today = localPeriod(now, timeZone).day;
  return {
    streak: {
      current: effectiveStreak(data.streak_current, data.last_active_date, data.freezes, today),
      longest: data.streak_longest,
      lastActiveDate: data.last_active_date,
      freezes: data.freezes,
    },
    xp: { total: data.xp_total },
    sparks: { balance: data.spark_balance },
  };
}

interface CompletionRow {
  lesson_id: string;
  completed_at: string;
  xp: number;
  accuracy: number | null;
}

/** Rows per request. The API returns at most 1000 at a time. */
const PAGE = 1000;

/** The latest completion of each lesson, newest first. */
export function latestPerLesson(rows: CompletionRow[]): RestoreResponse["lessons"] {
  const latest = new Map<string, CompletionRow>();
  for (const row of rows) {
    const seen = latest.get(row.lesson_id);
    if (!seen || Date.parse(row.completed_at) > Date.parse(seen.completed_at)) latest.set(row.lesson_id, row);
  }
  return [...latest.values()]
    .sort((a, b) => Date.parse(b.completed_at) - Date.parse(a.completed_at))
    .map((row) => ({
      lessonId: row.lesson_id,
      completedAt: new Date(row.completed_at).toISOString(),
      xp: row.xp,
      accuracy: row.accuracy,
    }));
}

/** Everything a new device needs (GET /progress). Every query filters by user id. */
export async function restoreProgress(db: Db, user: AuthUser, now = new Date()): Promise<RestoreResponse> {
  const rows: CompletionRow[] = [];
  for (let from = 0;; from += PAGE) {
    const { data, error } = await db.from("lesson_progress")
      .select("lesson_id, completed_at, xp, accuracy")
      .eq("user_id", user.id)
      .order("completed_at", { ascending: false })
      .order("id")
      .range(from, from + PAGE - 1)
      .returns<CompletionRow[]>();
    if (error) throw new Error(error.message);
    rows.push(...(data ?? []));
    if ((data ?? []).length < PAGE) break;
  }
  const [profile, streak, xp] = await Promise.all([
    db.from("profiles").select("timezone, daily_goal_minutes").eq("id", user.id)
      .maybeSingle<{ timezone: string; daily_goal_minutes: number | null }>(),
    db.from("streaks").select("current, longest, last_active_date, freezes").eq("user_id", user.id)
      .maybeSingle<{ current: number; longest: number; last_active_date: string | null; freezes: number }>(),
    db.rpc("xp_total", { p_user_id: user.id }),
  ]);
  for (const result of [profile, streak, xp]) {
    if (result.error) throw new Error(result.error.message);
  }
  const today = localPeriod(now, safeTimeZone(profile.data?.timezone ?? "UTC")).day;
  const lastActiveDate = streak.data?.last_active_date ?? null;
  const freezes = streak.data?.freezes ?? 0;
  return {
    lessons: latestPerLesson(rows),
    streak: {
      current: effectiveStreak(streak.data?.current ?? 0, lastActiveDate, freezes, today),
      longest: streak.data?.longest ?? 0,
      lastActiveDate,
      freezes,
    },
    xp: { total: (xp.data as number | null) ?? 0 },
    dailyGoalMinutes: profile.data?.daily_goal_minutes ?? null,
  };
}

/** Moves the guest's rows into the target account in one transaction. */
export async function mergeGuestProgress(db: Db, guest: AuthUser, target: AuthUser): Promise<MergeGuestResponse> {
  const { data, error } = await db.rpc("merge_guest_progress", { p_guest: guest.id, p_target: target.id })
    .single<{ lessons: number; xp: number }>();
  if (error || !data) throw new Error(error?.message ?? "merge_guest_progress returned nothing");
  return { merged: true, lessons: data.lessons, xp: Math.max(0, data.xp) };
}
