// End-to-end check of GET /me against the local stack (`supabase start`).
// Runs only when SUPABASE_LOCAL_URL and SUPABASE_LOCAL_ANON_KEY are set, see backend/README.md.
import { assertEquals } from "jsr:@std/assert@1";
import { MeResponseSchema } from "../_shared/schemas/me.ts";

const baseUrl = Deno.env.get("SUPABASE_LOCAL_URL");
const anonKey = Deno.env.get("SUPABASE_LOCAL_ANON_KEY");

Deno.test({
  name: "GET /me for a new guest returns balance 0 (local stack)",
  ignore: !baseUrl || !anonKey,
  async fn() {
    const signUp = await fetch(`${baseUrl}/auth/v1/signup`, {
      method: "POST",
      headers: { apikey: anonKey!, "Content-Type": "application/json" },
      body: JSON.stringify({}),
    });
    assertEquals(signUp.status, 200, await signUp.clone().text());
    const session = await signUp.json();

    const res = await fetch(`${baseUrl}/functions/v1/me`, {
      headers: { Authorization: `Bearer ${session.access_token}`, apikey: anonKey! },
    });
    const body = await res.json();
    assertEquals(res.status, 200, JSON.stringify(body));
    assertEquals(MeResponseSchema.safeParse(body).success, true, JSON.stringify(body));
    assertEquals(body.profile.id, session.user.id);
    assertEquals(body.profile.isGuest, true);
    assertEquals(body.sparks, { balance: 0 });
    assertEquals(body.xp, { total: 0 });
    assertEquals(body.streak, { current: 0, longest: 0, lastActiveDate: null, freezes: 0 });
    assertEquals(body.entitlement, { isPaid: false, plan: "free", expiresAt: null });

    const unauthorized = await fetch(`${baseUrl}/functions/v1/me`, {
      headers: { Authorization: `Bearer ${anonKey}`, apikey: anonKey! },
    });
    const error = await unauthorized.json();
    assertEquals(unauthorized.status, 401, JSON.stringify(error));
  },
});

Deno.test({
  name: "DELETE /me removes a guest and their Spark ledger (local stack)",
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

    // A ledger row exists, so the cascade must get past the append-only triggers.
    const claim = await fetch(`${baseUrl}/functions/v1/sparks/claim-daily`, { method: "POST", headers });
    const claimBody = await claim.json();
    assertEquals(claim.status, 200, JSON.stringify(claimBody));

    const del = await fetch(`${baseUrl}/functions/v1/me`, { method: "DELETE", headers });
    const delBody = await del.json();
    assertEquals(del.status, 200, JSON.stringify(delBody));
    assertEquals(delBody, { deleted: true, appleTokenRevoked: false });

    const after = await fetch(`${baseUrl}/functions/v1/me`, { headers });
    const afterBody = await after.json();
    assertEquals(after.status, 401, JSON.stringify(afterBody));
  },
});
