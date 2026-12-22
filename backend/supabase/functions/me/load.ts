import { ApiError } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import type { Db } from "../_shared/db.ts";
import type { MeResponse, PatchMeBody } from "../_shared/schemas/me.ts";
import { type LearningPlan, LearningPlanSchema } from "../_shared/schemas/plan.ts";

interface ProfileRow {
  id: string;
  display_name: string | null;
  experience_level: string | null;
  goal: string | null;
  daily_goal_minutes: number | null;
  timezone: string;
  reminder_time: string | null;
  reminder_auto: boolean;
  created_at: string;
  learning_plan: unknown;
}

interface StreakRow {
  current: number;
  longest: number;
  last_active_date: string | null;
  freezes: number;
}

interface EntitlementRow {
  is_paid: boolean;
  plan: "free" | "subscription" | "lifetime";
  expires_at: string | null;
}

/**
 * The stored plan. One an older or newer app wrote in another shape reads as "no plan", so it can
 * never break GET /me; the app then makes a new one.
 */
export function toLearningPlan(value: unknown): LearningPlan | null {
  const parsed = LearningPlanSchema.safeParse(value);
  return parsed.success ? parsed.data : null;
}

/** Postgres `time` comes back as "HH:MM:SS"; the API uses "HH:MM". */
export function toHourMinute(time: string | null): string | null {
  return time === null ? null : time.slice(0, 5);
}

export function toMeResponse(
  user: AuthUser,
  profile: ProfileRow,
  streak: StreakRow | null,
  entitlement: EntitlementRow | null,
  xpTotal: number,
  sparkBalance: number,
): MeResponse {
  return {
    profile: {
      id: profile.id,
      displayName: profile.display_name,
      experienceLevel: profile.experience_level,
      goal: profile.goal,
      dailyGoalMinutes: profile.daily_goal_minutes,
      timezone: profile.timezone,
      reminderTime: toHourMinute(profile.reminder_time),
      reminderAuto: profile.reminder_auto,
      isGuest: user.isAnonymous,
      createdAt: profile.created_at,
      learningPlan: toLearningPlan(profile.learning_plan),
    },
    streak: {
      current: streak?.current ?? 0,
      longest: streak?.longest ?? 0,
      lastActiveDate: streak?.last_active_date ?? null,
      freezes: streak?.freezes ?? 0,
    },
    xp: { total: xpTotal },
    entitlement: {
      isPaid: entitlement?.is_paid ?? false,
      plan: entitlement?.plan ?? "free",
      expiresAt: entitlement?.expires_at ?? null,
    },
    sparks: { balance: sparkBalance },
  };
}

/** Reads everything GET /me returns. Uses the service role, so every query filters by user id. */
export async function loadMe(db: Db, user: AuthUser): Promise<MeResponse> {
  const [profile, streak, entitlement, xp, sparks] = await Promise.all([
    db.from("profiles")
      .select(
        "id, display_name, experience_level, goal, daily_goal_minutes, timezone, reminder_time, reminder_auto, created_at, learning_plan",
      )
      .eq("id", user.id)
      .maybeSingle<ProfileRow>(),
    db.from("streaks")
      .select("current, longest, last_active_date, freezes")
      .eq("user_id", user.id)
      .maybeSingle<StreakRow>(),
    db.from("entitlements")
      .select("is_paid, plan, expires_at")
      .eq("user_id", user.id)
      .maybeSingle<EntitlementRow>(),
    db.rpc("xp_total", { p_user_id: user.id }),
    db.rpc("spark_balance", { p_user_id: user.id }),
  ]);

  for (const result of [profile, streak, entitlement, xp, sparks]) {
    if (result.error) throw new Error(result.error.message);
  }
  if (!profile.data) {
    throw new ApiError("NOT_FOUND", "Profile not found.");
  }

  return toMeResponse(
    user,
    profile.data,
    streak.data,
    entitlement.data,
    Number(xp.data ?? 0),
    Number(sparks.data ?? 0),
  );
}

/** Maps a PATCH /me body to `profiles` columns. Fields left out stay as they are. */
export function toProfileUpdate(patch: PatchMeBody): Record<string, unknown> {
  const row: Record<string, unknown> = {};
  if (patch.experienceLevel !== undefined) row.experience_level = patch.experienceLevel;
  if (patch.goal !== undefined) row.goal = patch.goal;
  if (patch.dailyGoalMinutes !== undefined) row.daily_goal_minutes = patch.dailyGoalMinutes;
  if (patch.timezone !== undefined) row.timezone = patch.timezone;
  if (patch.reminderTime !== undefined) row.reminder_time = patch.reminderTime;
  if (patch.reminderAuto !== undefined) row.reminder_auto = patch.reminderAuto;
  if (patch.learningPlan !== undefined) row.learning_plan = patch.learningPlan;
  return row;
}

/** Writes a PATCH /me body to the learner's own profile row (service role, filtered by id). */
export async function updateProfile(db: Db, user: AuthUser, patch: PatchMeBody): Promise<void> {
  const { error } = await db.from("profiles").update(toProfileUpdate(patch)).eq("id", user.id);
  if (error) throw new Error(error.message);
}
