import { ApiError } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import type { Db } from "../_shared/db.ts";
import type { MePatch, MeResponse } from "../_shared/schemas/me.ts";

type Profile = MeResponse["profile"];

export interface ProfileRow {
  id: string;
  display_name: string | null;
  daily_goal_minutes: number | null;
  timezone: string;
  reminder_time: string | null;
  reminder_auto: boolean;
  created_at: string;
  shipped_level: Profile["shippedLevel"];
  git_level: Profile["gitLevel"];
  ai_tools: Profile["aiTools"];
  build_goal: Profile["buildGoal"];
  learner_profile: Profile["learnerProfile"];
  tool_family: Profile["toolFamily"];
  setup_completed_at: string | null;
}

const PROFILE_COLUMNS = [
  "id",
  "display_name",
  "daily_goal_minutes",
  "timezone",
  "reminder_time",
  "reminder_auto",
  "created_at",
  "shipped_level",
  "git_level",
  "ai_tools",
  "build_goal",
  "learner_profile",
  "tool_family",
  "setup_completed_at",
].join(", ");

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
      dailyGoalMinutes: profile.daily_goal_minutes,
      timezone: profile.timezone,
      reminderTime: toHourMinute(profile.reminder_time),
      reminderAuto: profile.reminder_auto,
      isGuest: user.isAnonymous,
      createdAt: profile.created_at,
      shippedLevel: profile.shipped_level,
      gitLevel: profile.git_level,
      aiTools: profile.ai_tools,
      buildGoal: profile.build_goal,
      learnerProfile: profile.learner_profile,
      toolFamily: profile.tool_family,
      setupCompletedAt: profile.setup_completed_at,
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
      .select(PROFILE_COLUMNS)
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

/**
 * Maps a validated PATCH /me body to `profiles` columns. Writing the setup
 * group also sets `setup_completed_at` to `now` (docs/13-backend-api.md).
 */
export function toProfileUpdate(patch: MePatch, now: Date): Record<string, unknown> {
  const update: Record<string, unknown> = {};
  if (patch.dailyGoalMinutes !== undefined) update.daily_goal_minutes = patch.dailyGoalMinutes;
  if (patch.timezone !== undefined) update.timezone = patch.timezone;
  if (patch.reminderTime !== undefined) update.reminder_time = patch.reminderTime;
  if (patch.reminderAuto !== undefined) update.reminder_auto = patch.reminderAuto;
  if (patch.shippedLevel !== undefined) {
    update.shipped_level = patch.shippedLevel;
    update.git_level = patch.gitLevel;
    update.ai_tools = patch.aiTools;
    update.build_goal = patch.buildGoal;
    update.learner_profile = patch.learnerProfile;
    update.tool_family = patch.toolFamily;
    update.setup_completed_at = now.toISOString();
  }
  return update;
}

/** Applies PATCH /me to the caller's own profile row. The id comes from the JWT only. */
export async function updateMe(db: Db, user: AuthUser, patch: MePatch): Promise<void> {
  const { data, error } = await db.from("profiles")
    .update(toProfileUpdate(patch, new Date()))
    .eq("id", user.id)
    .select("id");
  if (error) throw new Error(error.message);
  if (!data || data.length === 0) {
    throw new ApiError("NOT_FOUND", "Profile not found.");
  }
}
