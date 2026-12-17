import { assertEquals, assertRejects } from "jsr:@std/assert@1";
import { ApiError } from "../errors.ts";
import { createAlertSink } from "./alerts.ts";
import {
  type AdmitArgs,
  type AdmitOutcome,
  DEFAULT_GATE_CONFIG,
  type GateDeps,
  type GateStore,
  loadGateConfig,
  type SpendAlert,
  withAIGate,
} from "./gate.ts";
import type { Tier } from "./run.ts";

const USER = "6f1c1a2e-3b4d-4c5e-8f90-112233445566";
const REQ = { userId: USER, useCase: "prompt_duel", cost: 1, reason: "spend_prompt_duel" as const, refId: "ex-1" };

class FakeStore implements GateStore {
  tier: Tier = "free";
  outcome: AdmitOutcome = "admitted";
  balance = 10;
  spendError: Error | null = null;
  alertDue = false;
  alertError: Error | null = null;
  admitted: AdmitArgs[] = [];
  spends: { amount: number; reason: string; refId: string | null }[] = [];

  tierOf() {
    return Promise.resolve(this.tier);
  }
  admit(args: AdmitArgs) {
    this.admitted.push(args);
    return Promise.resolve({ outcome: this.outcome, balance: this.balance, tierSpendUSD: 0.5 });
  }
  spend(_userId: string, amount: number, reason: string, refId: string | null) {
    if (this.spendError) return Promise.reject(this.spendError);
    this.spends.push({ amount, reason, refId });
    this.balance -= amount;
    return Promise.resolve(this.balance);
  }
  claimSpendAlert() {
    if (this.alertError) return Promise.reject(this.alertError);
    const alert = this.alertDue;
    this.alertDue = false;
    return Promise.resolve({ alert, spendUSD: 1.1 });
  }
}

function setup(): { store: FakeStore; alerts: SpendAlert[]; deps: GateDeps } {
  const store = new FakeStore();
  const alerts: SpendAlert[] = [];
  const deps: GateDeps = {
    store,
    alerts: {
      spendAlert: (a) => {
        alerts.push(a);
        return Promise.resolve();
      },
    },
    config: DEFAULT_GATE_CONFIG,
  };
  return { store, alerts, deps };
}

async function refusedWith(deps: GateDeps, code: string): Promise<{ ran: boolean; error: ApiError }> {
  let ran = false;
  const error = await assertRejects(
    () =>
      withAIGate(deps, REQ, () => {
        ran = true;
        return Promise.resolve("answer");
      }),
    ApiError,
  );
  assertEquals(error.code, code);
  return { ran, error };
}

Deno.test("success charges the Spark cost once, after the work", async () => {
  const { store, deps } = setup();
  const result = await withAIGate(deps, REQ, (tier) => {
    assertEquals(store.spends.length, 0, "nothing is spent before the work finishes");
    return Promise.resolve(`answer for ${tier}`);
  });
  assertEquals(result, { data: "answer for free", tier: "free", balance: 9, charged: 1 });
  assertEquals(store.spends, [{ amount: 1, reason: "spend_prompt_duel", refId: "ex-1" }]);
});

Deno.test("the tier picks the daily request limit and the tier spend cap", async () => {
  const { store, deps } = setup();
  await withAIGate(deps, REQ, () => Promise.resolve(1));
  store.tier = "paid";
  await withAIGate(deps, REQ, () => Promise.resolve(1));
  assertEquals(store.admitted.map((a) => [a.tier, a.dayLimit, a.tierCapUSD, a.minuteLimit, a.hourLimit]), [
    ["free", 20, 1.25, 5, 30],
    ["paid", 200, 2.0, 5, 30],
  ]);
});

Deno.test("out of Sparks: refused before the work, nothing charged", async () => {
  const { store, deps } = setup();
  store.outcome = "out_of_sparks";
  store.balance = 0;
  const { ran, error } = await refusedWith(deps, "OUT_OF_SPARKS");
  assertEquals(ran, false);
  assertEquals(error.details, { balance: 0, needed: 1 });
  assertEquals(store.spends.length, 0);
});

Deno.test("burst and hourly limits refuse with RATE_LIMITED", async () => {
  for (const [outcome, window] of [["rate_limited_minute", "minute"], ["rate_limited_hour", "hour"]] as const) {
    const { store, deps } = setup();
    store.outcome = outcome;
    const { ran, error } = await refusedWith(deps, "RATE_LIMITED");
    assertEquals([ran, error.status, error.details.window], [false, 429, window]);
    assertEquals(store.spends.length, 0);
  }
});

Deno.test("per-user and tier daily caps refuse with DAILY_CAP_REACHED (the app shows the fallback)", async () => {
  for (const [outcome, scope] of [["user_daily_cap", "user"], ["tier_daily_cap", "tier"]] as const) {
    const { store, deps } = setup();
    store.outcome = outcome;
    const { ran, error } = await refusedWith(deps, "DAILY_CAP_REACHED");
    assertEquals([ran, error.details.scope], [false, scope]);
    assertEquals(store.spends.length, 0);
  }
});

Deno.test("a failed AI call charges nothing and keeps its error", async () => {
  const { store, deps } = setup();
  const error = await assertRejects(
    () => withAIGate(deps, REQ, () => Promise.reject(new ApiError("AI_UNAVAILABLE", "The AI is unavailable."))),
    ApiError,
  );
  assertEquals(error.code, "AI_UNAVAILABLE");
  assertEquals(store.spends.length, 0);
  assertEquals(store.balance, 10);
});

Deno.test("losing a race for the last Spark still returns the finished result", async () => {
  const { store, deps } = setup();
  store.spendError = new ApiError("OUT_OF_SPARKS", "Not enough Sparks.", { balance: 0 });
  const result = await withAIGate(deps, REQ, () => Promise.resolve("answer"));
  assertEquals([result.data, result.charged, result.balance], ["answer", 0, 0]);
});

Deno.test("a zero-cost request (pool exercise) is gated but charges nothing", async () => {
  const { store, deps } = setup();
  const result = await withAIGate(deps, { ...REQ, cost: 0 }, () => Promise.resolve("ok"));
  assertEquals([result.charged, store.spends.length, store.admitted.length], [0, 0, 1]);
});

Deno.test("the spend alert is sent when claimed, and an alert failure never fails the request", async () => {
  const { store, alerts, deps } = setup();
  store.alertDue = true;
  await withAIGate(deps, REQ, () => Promise.resolve("ok"));
  assertEquals(alerts, [{ tier: "free", spendUSD: 1.1, capUSD: 1.25, ratio: 0.8 }]);
  await withAIGate(deps, REQ, () => Promise.resolve("ok"));
  assertEquals(alerts.length, 1);

  store.alertError = new Error("db down");
  const result = await withAIGate(deps, REQ, () => Promise.resolve("ok"));
  assertEquals(result.charged, 1);
});

Deno.test("gate config reads secrets and ignores bad values", () => {
  const env: Record<string, string> = {
    AI_FREE_DAILY_CAP_USD: "0.5",
    AI_PAID_DAILY_CAP_USD: "nope",
    AI_RATE_PER_HOUR: "12",
    AI_RATE_PER_MINUTE: "2.5",
    AI_ALERT_RATIO: "3",
  };
  const config = loadGateConfig((name) => env[name]);
  assertEquals(config.tierCapUSD, { free: 0.5, paid: 2.0 });
  assertEquals([config.hourLimit, config.minuteLimit, config.alertRatio], [12, 5, 0.8]);
  assertEquals(config.dayLimit, { free: 20, paid: 200 });
});

Deno.test("alert email is sent only when the email secrets are set", async () => {
  const calls: { url: string; body: Record<string, unknown> }[] = [];
  const fakeFetch = ((url: string, init: RequestInit) => {
    calls.push({ url, body: JSON.parse(String(init.body)) });
    return Promise.resolve(new Response("{}", { status: 200 }));
  }) as typeof fetch;
  const alert = { tier: "paid" as const, spendUSD: 1.7, capUSD: 2, ratio: 0.8 };

  await createAlertSink(() => undefined, fakeFetch).spendAlert(alert);
  assertEquals(calls.length, 0);

  const env: Record<string, string> = {
    RESEND_API_KEY: "k",
    ALERT_EMAIL_TO: "owner@example.test",
    ALERT_EMAIL_FROM: "a@b.test",
  };
  await createAlertSink((name) => env[name], fakeFetch).spendAlert(alert);
  assertEquals(calls[0].url, "https://api.resend.com/emails");
  assertEquals(calls[0].body.to, ["owner@example.test"]);
  assertEquals(calls[0].body.subject, "AI spend alert: paid tier at 85% of today's cap");
});
