import { assertEquals } from "jsr:@std/assert@1";
import {
  type AppliedEvent,
  authorized,
  candidateUserIds,
  createRevenueCatHandler,
  type RevenueCatDeps,
} from "./handler.ts";
import { productFor } from "../_shared/products.ts";

const URL_ = "http://localhost/functions/v1/revenuecat/webhook";
const SECRET = "test-webhook-secret";
const LEARNER = "6f1c1a2e-3b4d-4c5e-8f90-112233445566";

function event(overrides: Record<string, unknown> = {}) {
  return {
    api_version: "1.0",
    event: {
      id: "evt-1",
      type: "NON_RENEWING_PURCHASE",
      app_user_id: LEARNER,
      original_app_user_id: LEARNER,
      aliases: [LEARNER],
      product_id: "one.nullstack.learn.sparks.500",
      transaction_id: "2000000000000001",
      original_transaction_id: "2000000000000001",
      purchased_at_ms: 1_766_000_000_000,
      expiration_at_ms: null,
      environment: "PRODUCTION",
      store: "APP_STORE",
      price: 2.99,
      ...overrides,
    },
  };
}

function setup(overrides: Partial<RevenueCatDeps> = {}) {
  const applied: AppliedEvent[] = [];
  const handler = createRevenueCatHandler({
    secret: SECRET,
    knownUserIds: (ids) => Promise.resolve(new Set(ids.filter((id) => id === LEARNER))),
    applyEvent: (e) => {
      applied.push(e);
      return Promise.resolve(e.userId ? "applied" : "unmatched");
    },
    ...overrides,
  });
  return { handler, applied };
}

function post(body: unknown, auth: string | null = SECRET): Request {
  const headers: Record<string, string> = { "Content-Type": "application/json" };
  if (auth !== null) headers.Authorization = auth;
  return new Request(URL_, { method: "POST", headers, body: JSON.stringify(body) });
}

Deno.test("a Spark pack purchase is applied with its pack size", async () => {
  const { handler, applied } = setup();
  const res = await handler(post(event()));
  assertEquals(res.status, 200);
  assertEquals(await res.json(), { received: true, outcome: "applied" });
  assertEquals(applied.length, 1);
  assertEquals(applied[0].userId, LEARNER);
  assertEquals(applied[0].productKind, "consumable");
  assertEquals(applied[0].sparks, 500);
  assertEquals(applied[0].environment, "production");
  assertEquals(applied[0].transactionId, "2000000000000001");
});

Deno.test("a subscription carries its expiry", async () => {
  const { handler, applied } = setup();
  await handler(post(event({
    type: "RENEWAL",
    product_id: "one.nullstack.learn.pro.annual",
    expiration_at_ms: Date.UTC(2027, 11, 18),
    environment: "SANDBOX",
  })));
  assertEquals(applied[0].productKind, "subscription");
  assertEquals(applied[0].sparks, null);
  assertEquals(applied[0].expiresAt, "2027-12-18T00:00:00.000Z");
  assertEquals(applied[0].environment, "sandbox");
});

Deno.test("a refund passes the cancel reason through", async () => {
  const { handler, applied } = setup();
  await handler(post(event({ type: "CANCELLATION", cancel_reason: "CUSTOMER_SUPPORT" })));
  assertEquals(applied[0].type, "CANCELLATION");
  assertEquals(applied[0].cancelReason, "CUSTOMER_SUPPORT");
});

Deno.test("a wrong or missing secret is refused and applies nothing", async () => {
  for (const auth of [null, "nope", `Bearer nope`, ""]) {
    const { handler, applied } = setup();
    const res = await handler(post(event(), auth));
    assertEquals(res.status, 401, String(auth));
    assertEquals((await res.json()).error.code, "UNAUTHORIZED");
    assertEquals(applied.length, 0);
  }
});

Deno.test("the secret is accepted raw or as a bearer token", async () => {
  assertEquals(await authorized(SECRET, SECRET), true);
  assertEquals(await authorized(`Bearer ${SECRET}`, SECRET), true);
  assertEquals(await authorized(`${SECRET}x`, SECRET), false);
});

Deno.test("without a configured secret every request is refused", async () => {
  const { handler, applied } = setup({ secret: undefined });
  const res = await handler(post(event()));
  assertEquals(res.status, 500);
  assertEquals(applied.length, 0);
});

Deno.test("an invalid body is a validation error", async () => {
  const { handler, applied } = setup();
  const res = await handler(post({ event: { type: "RENEWAL" } }));
  assertEquals(res.status, 400);
  assertEquals((await res.json()).error.code, "VALIDATION_ERROR");
  assertEquals(applied.length, 0);
});

Deno.test("an anonymous RevenueCat id is recorded as unmatched", async () => {
  const { handler, applied } = setup();
  const res = await handler(post(event({
    app_user_id: "$RCAnonymousID:abc",
    original_app_user_id: "$RCAnonymousID:abc",
    aliases: ["$RCAnonymousID:abc"],
  })));
  assertEquals((await res.json()).outcome, "unmatched");
  assertEquals(applied[0].userId, null);
  assertEquals(applied[0].appUserId, "$RCAnonymousID:abc");
});

Deno.test("a learner id found only in aliases is matched", () => {
  const ids = candidateUserIds(
    event({
      app_user_id: "$RCAnonymousID:abc",
      original_app_user_id: "$RCAnonymousID:abc",
      aliases: ["$RCAnonymousID:abc", LEARNER.toUpperCase()],
    }).event as never,
  );
  assertEquals(ids, [LEARNER]);
});

Deno.test("a transfer goes to the destination learner", async () => {
  const { handler, applied } = setup();
  await handler(post(event({
    type: "TRANSFER",
    app_user_id: null,
    product_id: null,
    transaction_id: null,
    original_transaction_id: null,
    transferred_from: ["$RCAnonymousID:abc"],
    transferred_to: [LEARNER],
  })));
  assertEquals(applied[0].userId, LEARNER);
  assertEquals(applied[0].appUserId, LEARNER);
  assertEquals(applied[0].transferredFrom, ["$RCAnonymousID:abc"]);
});

Deno.test("unknown products never get a kind", () => {
  assertEquals(productFor("com.other.app.pro"), null);
  assertEquals(productFor(null), null);
  assertEquals(productFor("one.nullstack.learn.sparks.1500"), { kind: "consumable", sparks: 1_500 });
});

Deno.test("wrong method and path use the standard error format", async () => {
  const { handler } = setup();
  const get = await handler(new Request(URL_));
  assertEquals(get.status, 405);
  const other = await handler(new Request("http://localhost/functions/v1/revenuecat/nope", { method: "POST" }));
  assertEquals(other.status, 404);
});

Deno.test("a database failure returns 500 so RevenueCat retries", async () => {
  const { handler } = setup({ applyEvent: () => Promise.reject(new Error("db down")) });
  const res = await handler(post(event()));
  assertEquals(res.status, 500);
  assertEquals((await res.json()).error.code, "INTERNAL");
});
