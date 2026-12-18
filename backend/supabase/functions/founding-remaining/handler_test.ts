import { assertEquals } from "jsr:@std/assert@1";
import { createFoundingHandler, toFoundingResponse } from "./handler.ts";

const URL_ = "http://localhost/functions/v1/founding-remaining";

Deno.test("returns the remaining spots with cache and CORS headers", async () => {
  const handler = createFoundingHandler({ countRemaining: () => Promise.resolve(312) });
  const res = await handler(new Request(URL_));
  assertEquals(res.status, 200);
  assertEquals(await res.json(), { total: 500, remaining: 312, live: true });
  assertEquals(res.headers.get("Cache-Control"), "public, max-age=300");
  assertEquals(res.headers.get("Access-Control-Allow-Origin"), "*");
});

Deno.test("never below 0 and the offer ends at 0", () => {
  assertEquals(toFoundingResponse(0), { total: 500, remaining: 0, live: false });
  assertEquals(toFoundingResponse(-3), { total: 500, remaining: 0, live: false });
  assertEquals(toFoundingResponse(900), { total: 500, remaining: 500, live: true });
  assertEquals(toFoundingResponse(Number.NaN), { total: 500, remaining: 0, live: false });
});

Deno.test("the count is cached for 5 minutes", async () => {
  let calls = 0;
  let clock = 0;
  const handler = createFoundingHandler({
    countRemaining: () => Promise.resolve(500 - ++calls),
    now: () => clock,
  });
  assertEquals((await (await handler(new Request(URL_))).json()).remaining, 499);
  clock = 299_000;
  assertEquals((await (await handler(new Request(URL_))).json()).remaining, 499);
  clock = 300_000;
  assertEquals((await (await handler(new Request(URL_))).json()).remaining, 498);
  assertEquals(calls, 2);
});

Deno.test("a database failure is a standard error and is not cached", async () => {
  let fail = true;
  const handler = createFoundingHandler({
    countRemaining: () => fail ? Promise.reject(new Error("down")) : Promise.resolve(10),
  });
  const res = await handler(new Request(URL_));
  assertEquals(res.status, 500);
  assertEquals((await res.json()).error.code, "INTERNAL");
  fail = false;
  assertEquals((await (await handler(new Request(URL_))).json()).remaining, 10);
});

Deno.test("preflight, wrong method, and wrong path", async () => {
  const handler = createFoundingHandler({ countRemaining: () => Promise.resolve(1) });
  assertEquals((await handler(new Request(URL_, { method: "OPTIONS" }))).status, 204);
  assertEquals((await handler(new Request(URL_, { method: "POST" }))).status, 405);
  assertEquals((await handler(new Request(`${URL_}/x`))).status, 404);
});
