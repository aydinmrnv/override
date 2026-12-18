import { ApiError } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import type { Db } from "../_shared/db.ts";
import type { DailyKind, DailySlot } from "../_shared/daily-catch.ts";
import type { DailyResultRequest } from "../_shared/schemas/daily-bug.ts";
import type { StoredResult, SubmitOutcome } from "./handler.ts";

// Database reads and writes for /daily-bug. Uses the service role, so every query filters by id.

export async function learner(db: Db, user: AuthUser): Promise<{ timezone: string; isPaid: boolean }> {
  const [profile, entitlement] = await Promise.all([
    db.from("profiles").select("timezone").eq("id", user.id).maybeSingle<{ timezone: string }>(),
    db.from("entitlements").select("is_paid").eq("user_id", user.id).maybeSingle<{ is_paid: boolean }>(),
  ]);
  if (profile.error) throw new Error(profile.error.message);
  if (entitlement.error) throw new Error(entitlement.error.message);
  if (!profile.data) throw new ApiError("NOT_FOUND", "Profile not found.");
  return { timezone: profile.data.timezone, isPaid: entitlement.data?.is_paid ?? false };
}

interface DayRow {
  date: string;
  item_id: string;
  number: number | null;
  kind: DailyKind | null;
}

/** Stored days. Rows written before numbers existed (or partial overrides) are skipped. */
export async function dayRows(db: Db, from: string, to: string): Promise<DailySlot[]> {
  const { data, error } = await db.from("daily_bugs")
    .select("date, item_id, number, kind")
    .gte("date", from)
    .lte("date", to)
    .returns<DayRow[]>();
  if (error) throw new Error(error.message);
  return (data ?? [])
    .filter((r) => r.number !== null && r.kind !== null)
    .map((r) => ({ date: r.date, number: r.number!, kind: r.kind!, itemId: r.item_id }));
}

interface ResultRow {
  date: string;
  solved: boolean;
  time_ms: number | null;
}

export async function results(db: Db, user: AuthUser, from: string, to: string): Promise<StoredResult[]> {
  const { data, error } = await db.from("daily_bug_results")
    .select("date, solved, time_ms")
    .eq("user_id", user.id)
    .gte("date", from)
    .lte("date", to)
    .returns<ResultRow[]>();
  if (error) throw new Error(error.message);
  return await Promise.all((data ?? []).map(async (r) => {
    let topPercent: number | null = null;
    if (r.solved && r.time_ms !== null) {
      const pct = await db.rpc("daily_bug_top_percent", { p_date: r.date, p_time_ms: r.time_ms });
      if (pct.error) throw new Error(pct.error.message);
      topPercent = Number(pct.data);
    }
    return { date: r.date, solved: r.solved, timeMs: r.time_ms, topPercent };
  }));
}

export async function submit(
  db: Db,
  user: AuthUser,
  slot: DailySlot,
  result: DailyResultRequest,
): Promise<SubmitOutcome> {
  const { data, error } = await db.rpc("submit_daily_bug_result", {
    p_user_id: user.id,
    p_date: slot.date,
    p_number: slot.number,
    p_kind: slot.kind,
    p_item_id: slot.itemId,
    p_solved: result.solved,
    p_time_ms: result.timeMs,
  }).single<{
    result_solved: boolean;
    result_time_ms: number | null;
    top_percent: number | null;
    already_submitted: boolean;
  }>();
  if (error || !data) throw new Error(error?.message ?? "submit_daily_bug_result returned nothing");
  return {
    solved: data.result_solved,
    timeMs: data.result_time_ms,
    topPercent: data.top_percent,
    alreadySubmitted: data.already_submitted,
  };
}
