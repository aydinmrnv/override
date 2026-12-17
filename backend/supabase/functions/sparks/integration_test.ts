// End-to-end check of /sparks against the local stack (`supabase start`).
// Runs only when SUPABASE_LOCAL_URL and SUPABASE_LOCAL_ANON_KEY are set, see backend/README.md.
import { assertEquals } from "jsr:@std/assert@1";
import { ClaimResponseSchema, SparksResponseSchema } from "../_shared/schemas/sparks.ts";

const baseUrl = Deno.env.get("SUPABASE_LOCAL_URL");
const anonKey = Deno.env.get("SUPABASE_LOCAL_ANON_KEY");

Deno.test({
  name: "a new guest claims 10 Sparks once a day (local stack)",
  ignore: !baseUrl || !anonKey,
  async fn() {
    const signUp = await fetch(`${baseUrl}/auth/v1/signup`, {
      method: "POST",
      headers: { apikey: anonKey!, "Content-Type": "application/json" },
      body: JSON.stringify({}),
    });
    assertEquals(signUp.status, 200, await signUp.clone().text());
    const session = await signUp.json();
    const headers = { Authorization: `Bearer ${session.access_token}`, apikey: anonKey! };

    const before = await fetch(`${baseUrl}/functions/v1/sparks`, { headers });
    const beforeBody = await before.json();
    assertEquals(before.status, 200, JSON.stringify(beforeBody));
    assertEquals(SparksResponseSchema.safeParse(beforeBody).success, true, JSON.stringify(beforeBody));
    assertEquals(beforeBody.balance, 0);
    assertEquals(beforeBody.allowance.claimed, false);

    const first = await fetch(`${baseUrl}/functions/v1/sparks/claim-daily`, { method: "POST", headers });
    const firstBody = await first.json();
    assertEquals(first.status, 200, JSON.stringify(firstBody));
    assertEquals(ClaimResponseSchema.safeParse(firstBody).success, true, JSON.stringify(firstBody));
    assertEquals(firstBody.granted, 10);
    assertEquals(firstBody.balance, 10);

    const second = await fetch(`${baseUrl}/functions/v1/sparks/claim-daily`, { method: "POST", headers });
    const secondBody = await second.json();
    assertEquals(secondBody.granted, 0);
    assertEquals(secondBody.alreadyClaimed, true);

    const after = await (await fetch(`${baseUrl}/functions/v1/sparks`, { headers })).json();
    assertEquals(after.balance, 10);
    assertEquals(after.allowance.claimed, true);
    assertEquals(after.entries.length, 1);

    const me = await (await fetch(`${baseUrl}/functions/v1/me`, { headers })).json();
    assertEquals(me.sparks, { balance: 10 });
  },
});
