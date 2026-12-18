import { assertEquals } from "jsr:@std/assert@1";
import { deleteRevenueCatCustomer, revenueCatConfigFromEnv } from "./revenuecat.ts";

const CONFIG = { secretKey: "sk_test", projectId: "proj 1" };

Deno.test("RevenueCat config needs both secrets", () => {
  assertEquals(revenueCatConfigFromEnv(() => undefined), null);
  assertEquals(revenueCatConfigFromEnv((n) => (n === "REVENUECAT_SECRET_API_KEY" ? "sk" : undefined)), null);
  assertEquals(
    revenueCatConfigFromEnv((n) =>
      ({ REVENUECAT_SECRET_API_KEY: "sk", REVENUECAT_PROJECT_ID: "p" } as Record<string, string>)[n]
    ),
    { secretKey: "sk", projectId: "p" },
  );
});

Deno.test("deleting a customer calls the v2 endpoint with the secret key", async () => {
  const seen: { url: string; method?: string; auth?: string }[] = [];
  const ok = await deleteRevenueCatCustomer("user-1", CONFIG, (input, init) => {
    seen.push({
      url: String(input),
      method: init?.method,
      auth: new Headers(init?.headers).get("Authorization") ?? undefined,
    });
    return Promise.resolve(new Response("{}", { status: 200 }));
  });
  assertEquals(ok, true);
  assertEquals(seen, [{
    url: "https://api.revenuecat.com/v2/projects/proj%201/customers/user-1",
    method: "DELETE",
    auth: "Bearer sk_test",
  }]);
});

Deno.test("a missing customer counts as deleted; other failures do not, and nothing throws", async () => {
  const status = (code: number) => () => Promise.resolve(new Response("{}", { status: code }));
  assertEquals(await deleteRevenueCatCustomer("u", CONFIG, status(404)), true);
  assertEquals(await deleteRevenueCatCustomer("u", CONFIG, status(500)), false);
  assertEquals(await deleteRevenueCatCustomer("u", CONFIG, () => Promise.reject(new Error("offline"))), false);
});
