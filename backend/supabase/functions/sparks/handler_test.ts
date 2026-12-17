import { assertEquals } from "jsr:@std/assert@1";
import { ApiError } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import { ClaimResponseSchema, SparksResponseSchema } from "../_shared/schemas/sparks.ts";
import { createSparksHandler, type SparksDeps } from "./handler.ts";
import { allowanceFor, toEntry } from "./load.ts";

const USER: AuthUser = { id: "6f1c1a2e-3b4d-4c5e-8f90-112233445566", isAnonymous: false };
const BASE = "http://localhost/functions/v1/sparks";

function handler(overrides: Partial<SparksDeps> = {}) {
  return createSparksHandler({
    authenticate: () => Promise.resolve(USER),
    loadSparks: () =>
      Promise.resolve({
        balance: 10,
        allowance: { kind: "daily", amount: 10, period: "2026-12-17", claimed: true },
        entries: [toEntry({
          id: "0b6f1b7e-0d4e-4b0a-9a51-2f8f6f4b8c11",
          delta: 10,
          reason: "daily_grant",
          ref_id: "2026-12-17",
          created_at: "2026-12-17T08:00:00+00:00",
        })],
      }),
    claimAllowance: () =>
      Promise.resolve({ granted: 10, reason: "daily_grant", period: "2026-12-17", alreadyClaimed: false, balance: 10 }),
    ...overrides,
  });
}

Deno.test("GET /sparks returns balance, allowance, and entries", async () => {
  const res = await handler()(new Request(BASE));
  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(SparksResponseSchema.safeParse(body).success, true);
  assertEquals(body.entries[0], {
    id: "0b6f1b7e-0d4e-4b0a-9a51-2f8f6f4b8c11",
    delta: 10,
    reason: "daily_grant",
    refId: "2026-12-17",
    createdAt: "2026-12-17T08:00:00+00:00",
  });
});

Deno.test("POST /sparks/claim-daily returns the claim result", async () => {
  const res = await handler()(new Request(`${BASE}/claim-daily`, { method: "POST" }));
  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(ClaimResponseSchema.safeParse(body).success, true);
  assertEquals(body.granted, 10);
});

Deno.test("wrong methods and unknown paths use the standard error format", async () => {
  const cases: Array<[string, string, number]> = [
    [`${BASE}/claim-daily`, "GET", 405],
    [BASE, "POST", 405],
    [`${BASE}/nope`, "GET", 404],
  ];
  for (const [url, method, status] of cases) {
    const res = await handler()(new Request(url, { method }));
    assertEquals(res.status, status, `${method} ${url}`);
    assertEquals((await res.json()).error.code, "NOT_FOUND");
  }
});

Deno.test("no token returns UNAUTHORIZED and claims nothing", async () => {
  let claimed = false;
  const res = await handler({
    authenticate: () => Promise.reject(new ApiError("UNAUTHORIZED", "Sign in to continue.")),
    claimAllowance: () => {
      claimed = true;
      return Promise.reject(new Error("should not run"));
    },
  })(new Request(`${BASE}/claim-daily`, { method: "POST" }));
  assertEquals(res.status, 401);
  assertEquals(claimed, false);
});

Deno.test("unknown query parameters are rejected", async () => {
  const res = await handler()(new Request(`${BASE}?balance=9999`));
  assertEquals(res.status, 400);
  assertEquals((await res.json()).error.code, "VALIDATION_ERROR");
});

Deno.test("an invalid response shape is never sent", async () => {
  const res = await handler({
    claimAllowance: () =>
      Promise.resolve({ granted: -5, reason: "daily_grant", period: "x", alreadyClaimed: false, balance: 0 }),
  })(new Request(`${BASE}/claim-daily`, { method: "POST" }));
  assertEquals(res.status, 500);
  assertEquals((await res.json()).error.code, "INTERNAL");
});

Deno.test("allowance is daily for free and monthly for paid", () => {
  assertEquals(allowanceFor({ isPaid: false, day: "2026-12-17", month: "2026-12" }, false), {
    kind: "daily",
    amount: 10,
    period: "2026-12-17",
    claimed: false,
  });
  assertEquals(allowanceFor({ isPaid: true, day: "2026-12-17", month: "2026-12" }, true), {
    kind: "monthly",
    amount: 1500,
    period: "2026-12",
    claimed: true,
  });
});
