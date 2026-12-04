// End-to-end checks of GET and PATCH /me against the local stack (`supabase start`).
// Runs only when SUPABASE_LOCAL_URL and SUPABASE_LOCAL_ANON_KEY are set, see backend/README.md.
import { assertEquals } from "jsr:@std/assert@1";
import { MeResponseSchema } from "../_shared/schemas/me.ts";

const baseUrl = Deno.env.get("SUPABASE_LOCAL_URL");
const anonKey = Deno.env.get("SUPABASE_LOCAL_ANON_KEY");
const ignore = !baseUrl || !anonKey;

interface Session {
  access_token: string;
  user: { id: string };
}

async function signUpGuest(): Promise<Session> {
  const res = await fetch(`${baseUrl}/auth/v1/signup`, {
    method: "POST",
    headers: { apikey: anonKey!, "Content-Type": "application/json" },
    body: JSON.stringify({}),
  });
  assertEquals(res.status, 200, await res.clone().text());
  return await res.json();
}

function me(token: string, init: RequestInit = {}): Promise<Response> {
  return fetch(`${baseUrl}/functions/v1/me`, {
    ...init,
    headers: { Authorization: `Bearer ${token}`, apikey: anonKey!, "Content-Type": "application/json" },
  });
}

Deno.test({
  name: "GET /me for a new guest returns balance 0 (local stack)",
  ignore,
  async fn() {
    const session = await signUpGuest();
    const res = await me(session.access_token);
    const body = await res.json();
    assertEquals(res.status, 200, JSON.stringify(body));
    assertEquals(MeResponseSchema.safeParse(body).success, true, JSON.stringify(body));
    assertEquals(body.profile.id, session.user.id);
    assertEquals(body.profile.isGuest, true);
    assertEquals(body.profile.learnerProfile, null);
    assertEquals(body.profile.setupCompletedAt, null);
    assertEquals(body.sparks, { balance: 0 });
    assertEquals(body.xp, { total: 0 });
    assertEquals(body.streak, { current: 0, longest: 0, lastActiveDate: null, freezes: 0 });
    assertEquals(body.entitlement, { isPaid: false, plan: "free", expiresAt: null });

    const unauthorized = await me(anonKey!);
    const error = await unauthorized.json();
    assertEquals(unauthorized.status, 401, JSON.stringify(error));
  },
});

Deno.test({
  name: "PATCH /me stores the setup answers for the caller only (local stack)",
  ignore,
  async fn() {
    const a = await signUpGuest();
    const b = await signUpGuest();

    const setup = {
      shippedLevel: "prototype",
      gitLevel: "aiDoesIt",
      aiTools: ["chat", "appBuilder"],
      buildGoal: "website",
      learnerProfile: "builder",
      toolFamily: "appBuilder",
    };
    const res = await me(a.access_token, {
      method: "PATCH",
      body: JSON.stringify({ ...setup, dailyGoalMinutes: 10, timezone: "Europe/Sofia", reminderTime: "19:30" }),
    });
    const body = await res.json();
    assertEquals(res.status, 200, JSON.stringify(body));
    assertEquals(MeResponseSchema.safeParse(body).success, true, JSON.stringify(body));
    for (const [key, value] of Object.entries(setup)) {
      assertEquals(body.profile[key], value, key);
    }
    assertEquals(typeof body.profile.setupCompletedAt, "string");
    assertEquals(body.profile.dailyGoalMinutes, 10);
    assertEquals(body.profile.timezone, "Europe/Sofia");
    assertEquals(body.profile.reminderTime, "19:30");

    // GET returns the stored answers.
    const again = await (await me(a.access_token)).json();
    assertEquals(again.profile.learnerProfile, "builder");

    // A body naming another user is rejected, and B's row is untouched.
    const spoof = await me(a.access_token, {
      method: "PATCH",
      body: JSON.stringify({ id: b.user.id, ...setup }),
    });
    assertEquals(spoof.status, 400);
    assertEquals((await spoof.json()).error.code, "VALIDATION_ERROR");
    const other = await (await me(b.access_token)).json();
    assertEquals(other.profile.id, b.user.id);
    assertEquals(other.profile.learnerProfile, null);
    assertEquals(other.profile.setupCompletedAt, null);

    // Invalid values and partial sets are rejected.
    for (
      const invalid of [
        { ...setup, aiTools: ["none", "chat"] },
        { shippedLevel: "never" },
        { dailyGoalMinutes: 0 },
      ]
    ) {
      const bad = await me(a.access_token, { method: "PATCH", body: JSON.stringify(invalid) });
      assertEquals(bad.status, 400, JSON.stringify(invalid));
      assertEquals((await bad.json()).error.code, "VALIDATION_ERROR");
    }
  },
});
