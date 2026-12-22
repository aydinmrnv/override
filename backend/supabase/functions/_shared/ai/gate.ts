// The AI gate: every live AI request passes here (docs/06-ai-system.md, Sparks gate).
//
// Order:
//   1. Auth (done by the endpoint before calling the gate).
//   2. Entitlement (free or paid tier) and Spark balance        OUT_OF_SPARKS
//   3. Per-user limits: 5 a minute, 30 an hour                 RATE_LIMITED
//      and a daily hard cap (free 20, paid 200)                DAILY_CAP_REACHED
//   4. Tier daily spend cap (free $1.25, paid $2.00, config)   DAILY_CAP_REACHED
//   5. The work (one or more runStructured calls).
//   6. On success only: spend the Sparks. On failure: no charge.
//   7. If the tier's spend passed 80% of its cap, send one alert for the day.
//
// DAILY_CAP_REACHED tells the app to show the exercise's pre-generated fallback.
// Steps 2 to 4 run in one SQL function (ai_gate_admit) under the learner's lock.

import { ApiError } from "../errors.ts";
import type { Tier } from "./run.ts";

export type SpendReason = "spend_prompt_duel" | "spend_teach_back" | "spend_explain_bug" | "spend_pool";

export type AdmitOutcome =
  | "admitted"
  | "out_of_sparks"
  | "rate_limited_minute"
  | "rate_limited_hour"
  | "user_daily_cap"
  | "tier_daily_cap";

export interface AdmitArgs {
  userId: string;
  tier: Tier;
  useCase: string;
  cost: number;
  minuteLimit: number;
  hourLimit: number;
  dayLimit: number;
  tierCapUSD: number;
}

export interface AdmitResult {
  outcome: AdmitOutcome;
  balance: number;
  tierSpendUSD: number;
}

/** Database side of the gate. The Supabase version is in gate-store.ts; tests use a fake. */
export interface GateStore {
  tierOf(userId: string): Promise<Tier>;
  admit(args: AdmitArgs): Promise<AdmitResult>;
  /** Spends Sparks; throws ApiError OUT_OF_SPARKS if the balance is too low. Returns the new balance. */
  spend(userId: string, amount: number, reason: SpendReason, refId: string | null): Promise<number>;
  /** True exactly once per tier per UTC day, when spend first reaches ratio * cap. */
  claimSpendAlert(tier: Tier, capUSD: number, ratio: number): Promise<{ alert: boolean; spendUSD: number }>;
}

export interface SpendAlert {
  tier: Tier;
  spendUSD: number;
  capUSD: number;
  ratio: number;
}

export interface AlertSink {
  spendAlert(alert: SpendAlert): Promise<void>;
}

export interface GateConfig {
  minuteLimit: number;
  hourLimit: number;
  dayLimit: Record<Tier, number>;
  tierCapUSD: Record<Tier, number>;
  alertRatio: number;
}

export const DEFAULT_GATE_CONFIG: GateConfig = {
  minuteLimit: 5,
  hourLimit: 30,
  dayLimit: { free: 20, paid: 200 },
  tierCapUSD: { free: 1.25, paid: 2.0 },
  alertRatio: 0.8,
};

/** Reads overrides from Supabase secrets. Bad values fall back to the defaults. */
export function loadGateConfig(env: (name: string) => string | undefined): GateConfig {
  const num = (name: string, fallback: number, integer: boolean): number => {
    const raw = env(name);
    if (raw === undefined || raw.trim() === "") return fallback;
    const value = Number(raw);
    if (!Number.isFinite(value) || value <= 0 || (integer && !Number.isInteger(value))) return fallback;
    return value;
  };
  const d = DEFAULT_GATE_CONFIG;
  const ratio = num("AI_ALERT_RATIO", d.alertRatio, false);
  return {
    minuteLimit: num("AI_RATE_PER_MINUTE", d.minuteLimit, true),
    hourLimit: num("AI_RATE_PER_HOUR", d.hourLimit, true),
    dayLimit: {
      free: num("AI_FREE_DAILY_REQUESTS", d.dayLimit.free, true),
      paid: num("AI_PAID_DAILY_REQUESTS", d.dayLimit.paid, true),
    },
    tierCapUSD: {
      free: num("AI_FREE_DAILY_CAP_USD", d.tierCapUSD.free, false),
      paid: num("AI_PAID_DAILY_CAP_USD", d.tierCapUSD.paid, false),
    },
    alertRatio: ratio > 1 ? d.alertRatio : ratio,
  };
}

export interface GateDeps {
  store: GateStore;
  alerts: AlertSink;
  config: GateConfig;
}

export interface GateRequest {
  userId: string;
  /** Use case id for rate-limit bookkeeping, for example "prompt_duel". */
  useCase: string;
  /** Sparks charged on success (docs/06: Prompt Duel 1, Teach It Back 1, Explain 1, plan AI 0). */
  cost: number;
  /** The ledger reason. Null only for free requests. */
  reason: SpendReason | null;
  /** Exercise or attempt id written to the ledger row. */
  refId: string | null;
}

export interface GateResult<T> {
  data: T;
  tier: Tier;
  /** Balance after the charge. */
  balance: number;
  charged: number;
}

/**
 * Runs `work` behind the gate. `work` gets the learner's tier (runStructured logs cost per tier).
 * Any error thrown by `work` propagates and nothing is charged.
 */
export async function withAIGate<T>(
  deps: GateDeps,
  req: GateRequest,
  work: (tier: Tier) => Promise<T>,
): Promise<GateResult<T>> {
  if (!Number.isInteger(req.cost) || req.cost < 0) throw new Error("Spark cost must be a whole number >= 0");
  const { reason } = req;
  if (req.cost > 0 && reason === null) throw new Error("A request that costs Sparks needs a ledger reason");
  const { store, config } = deps;
  const tier = await store.tierOf(req.userId);
  const admitted = await store.admit({
    userId: req.userId,
    tier,
    useCase: req.useCase,
    cost: req.cost,
    minuteLimit: config.minuteLimit,
    hourLimit: config.hourLimit,
    dayLimit: config.dayLimit[tier],
    tierCapUSD: config.tierCapUSD[tier],
  });
  refuseUnlessAdmitted(admitted, req.cost);

  const data = await work(tier);

  let balance = admitted.balance;
  let charged = 0;
  if (req.cost > 0 && reason !== null) {
    try {
      balance = await store.spend(req.userId, req.cost, reason, req.refId);
      charged = req.cost;
    } catch (err) {
      // Two requests raced past the balance check. The work is done and paid for, so the
      // learner keeps the result; the shortfall is logged instead of failing the request.
      if (!(err instanceof ApiError && err.code === "OUT_OF_SPARKS")) throw err;
      warn("spark spend after success failed: balance too low", { useCase: req.useCase });
      balance = typeof err.details.balance === "number" ? err.details.balance : balance;
    }
  }

  await maybeAlert(deps, tier);
  return { data, tier, balance, charged };
}

function refuseUnlessAdmitted(r: AdmitResult, cost: number): void {
  switch (r.outcome) {
    case "admitted":
      return;
    case "out_of_sparks":
      throw new ApiError("OUT_OF_SPARKS", "Not enough Sparks.", { balance: r.balance, needed: cost });
    case "rate_limited_minute":
      throw new ApiError("RATE_LIMITED", "Too many requests. Try again in a minute.", { window: "minute" });
    case "rate_limited_hour":
      throw new ApiError("RATE_LIMITED", "Too many requests. Try again later.", { window: "hour" });
    case "user_daily_cap":
      throw new ApiError("DAILY_CAP_REACHED", "The AI is resting. Here's a practice version.", { scope: "user" });
    case "tier_daily_cap":
      throw new ApiError("DAILY_CAP_REACHED", "The AI is resting. Here's a practice version.", { scope: "tier" });
  }
}

async function maybeAlert(deps: GateDeps, tier: Tier): Promise<void> {
  const capUSD = deps.config.tierCapUSD[tier];
  const ratio = deps.config.alertRatio;
  try {
    const { alert, spendUSD } = await deps.store.claimSpendAlert(tier, capUSD, ratio);
    if (alert) await deps.alerts.spendAlert({ tier, spendUSD, capUSD, ratio });
  } catch (err) {
    // An alert problem never fails the learner's request.
    warn("spend alert failed", { tier, error: err instanceof Error ? err.message : String(err) });
  }
}

function warn(message: string, fields: Record<string, unknown>): void {
  console.warn(JSON.stringify({ level: "warn", message, ...fields }));
}
