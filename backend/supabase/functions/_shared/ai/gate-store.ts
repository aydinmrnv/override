// Supabase implementation of the gate's GateStore (service role client; every query filters by user).
import type { Db } from "../db.ts";
import { ApiError } from "../errors.ts";
import { createAlertSink } from "./alerts.ts";
import {
  type AdmitArgs,
  type AdmitOutcome,
  type AdmitResult,
  type GateDeps,
  type GateStore,
  loadGateConfig,
  type SpendReason,
} from "./gate.ts";
import type { Tier } from "./run.ts";

const OUTCOMES: readonly AdmitOutcome[] = [
  "admitted",
  "out_of_sparks",
  "rate_limited_minute",
  "rate_limited_hour",
  "user_daily_cap",
  "tier_daily_cap",
];

export function supabaseGateStore(db: Db): GateStore {
  return {
    async tierOf(userId: string): Promise<Tier> {
      const { data, error } = await db.from("entitlements").select("is_paid").eq("user_id", userId)
        .maybeSingle<{ is_paid: boolean }>();
      if (error) throw new Error(error.message);
      return data?.is_paid ? "paid" : "free";
    },

    async admit(a: AdmitArgs): Promise<AdmitResult> {
      const { data, error } = await db.rpc("ai_gate_admit", {
        p_user_id: a.userId,
        p_tier: a.tier,
        p_use_case: a.useCase,
        p_cost: a.cost,
        p_minute_limit: a.minuteLimit,
        p_hour_limit: a.hourLimit,
        p_day_limit: a.dayLimit,
        p_tier_cap_usd: a.tierCapUSD,
      }).single<{ outcome: string; balance: number; tier_spend_usd: number | string }>();
      if (error) throw new Error(error.message);
      if (!OUTCOMES.includes(data.outcome as AdmitOutcome)) throw new Error(`unknown gate outcome ${data.outcome}`);
      return {
        outcome: data.outcome as AdmitOutcome,
        balance: Number(data.balance),
        tierSpendUSD: Number(data.tier_spend_usd),
      };
    },

    async spend(userId: string, amount: number, reason: SpendReason, refId: string | null): Promise<number> {
      const { data, error } = await db.rpc("spend_sparks", {
        p_user_id: userId,
        p_amount: amount,
        p_reason: reason,
        p_ref_id: refId,
      });
      if (error) {
        if (error.message === "OUT_OF_SPARKS") {
          throw new ApiError("OUT_OF_SPARKS", "Not enough Sparks.", { balance: Number(error.details ?? 0) });
        }
        throw new Error(error.message);
      }
      return Number(data);
    },

    async claimSpendAlert(tier: Tier, capUSD: number, ratio: number) {
      const { data, error } = await db.rpc("ai_spend_alert_claim", {
        p_tier: tier,
        p_cap_usd: capUSD,
        p_ratio: ratio,
      }).single<{ alert: boolean; spend_usd: number | string }>();
      if (error) throw new Error(error.message);
      return { alert: data.alert, spendUSD: Number(data.spend_usd) };
    },
  };
}

/** Production gate wiring: Supabase store, email alerts, limits and caps from Supabase secrets. */
export function createGateDeps(
  db: Db,
  env: (name: string) => string | undefined = (name) => Deno.env.get(name),
): GateDeps {
  return { store: supabaseGateStore(db), alerts: createAlertSink(env), config: loadGateConfig(env) };
}
