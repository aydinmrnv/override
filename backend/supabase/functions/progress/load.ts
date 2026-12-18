import { ApiError } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import type { Db } from "../_shared/db.ts";
import { effectiveStreak, type SyncRequest, type SyncResponse, toSqlEvent } from "../_shared/schemas/progress.ts";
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
