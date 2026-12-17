import { ApiError } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import type { Db } from "../_shared/db.ts";
import type { ClaimResponse, SparksResponse } from "../_shared/schemas/sparks.ts";
import { FREE_DAILY_ALLOWANCE, localPeriod, PAID_MONTHLY_ALLOWANCE } from "../_shared/sparks.ts";

interface LedgerRow {
  id: string;
  delta: number;
  reason: SparksResponse["entries"][number]["reason"];
  ref_id: string | null;
  created_at: string;
}

interface Context {
  isPaid: boolean;
  day: string;
  month: string;
}

/** Plan and the learner's local day and month. Uses the service role, so every query filters by id. */
async function context(db: Db, user: AuthUser, now: Date): Promise<Context> {
  const [profile, entitlement] = await Promise.all([
    db.from("profiles").select("timezone").eq("id", user.id).maybeSingle<{ timezone: string }>(),
    db.from("entitlements").select("is_paid").eq("user_id", user.id).maybeSingle<{ is_paid: boolean }>(),
  ]);
  if (profile.error) throw new Error(profile.error.message);
  if (entitlement.error) throw new Error(entitlement.error.message);
  if (!profile.data) throw new ApiError("NOT_FOUND", "Profile not found.");
  return { isPaid: entitlement.data?.is_paid ?? false, ...localPeriod(now, profile.data.timezone) };
}

export function allowanceFor(ctx: Context, claimed: boolean): SparksResponse["allowance"] {
  return ctx.isPaid
    ? { kind: "monthly", amount: PAID_MONTHLY_ALLOWANCE, period: ctx.month, claimed }
    : { kind: "daily", amount: FREE_DAILY_ALLOWANCE, period: ctx.day, claimed };
}

export function toEntry(row: LedgerRow): SparksResponse["entries"][number] {
  return { id: row.id, delta: row.delta, reason: row.reason, refId: row.ref_id, createdAt: row.created_at };
}

export async function loadSparks(db: Db, user: AuthUser, now = new Date()): Promise<SparksResponse> {
  const ctx = await context(db, user, now);
  const allowance = allowanceFor(ctx, false);
  const [balance, entries, claim] = await Promise.all([
    db.rpc("spark_balance", { p_user_id: user.id }),
    db.from("spark_ledger")
      .select("id, delta, reason, ref_id, created_at")
      .eq("user_id", user.id)
      .order("created_at", { ascending: false })
      .limit(50)
      .returns<LedgerRow[]>(),
    db.from("spark_allowance_claims")
      .select("period")
      .eq("user_id", user.id)
      .eq("reason", ctx.isPaid ? "monthly_grant" : "daily_grant")
      .eq("period", allowance.period)
      .maybeSingle(),
  ]);
  for (const result of [balance, entries, claim]) {
    if (result.error) throw new Error(result.error.message);
  }
  return {
    balance: Number(balance.data ?? 0),
    allowance: { ...allowance, claimed: claim.data !== null },
    entries: (entries.data ?? []).map(toEntry),
  };
}

export async function claimAllowance(db: Db, user: AuthUser, now = new Date()): Promise<ClaimResponse> {
  const ctx = await context(db, user, now);
  const { data, error } = await db.rpc("claim_spark_allowance", {
    p_user_id: user.id,
    p_is_paid: ctx.isPaid,
    p_day: ctx.day,
    p_month: ctx.month,
  }).single<{
    reason: "daily_grant" | "monthly_grant";
    period: string;
    granted: number;
    already_claimed: boolean;
    balance: number;
  }>();
  if (error || !data) throw new Error(error?.message ?? "claim_spark_allowance returned nothing");
  return {
    granted: data.granted,
    reason: data.reason,
    period: data.period,
    alreadyClaimed: data.already_claimed,
    balance: data.balance,
  };
}
