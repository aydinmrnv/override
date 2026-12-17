import { assertEquals } from "jsr:@std/assert@1";
import { ApiError } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import { MeResponseSchema } from "../_shared/schemas/me.ts";
import { createMeHandler } from "./handler.ts";
import { toHourMinute, toMeResponse } from "./load.ts";

const USER: AuthUser = { id: "6f1c1a2e-3b4d-4c5e-8f90-112233445566", isAnonymous: true };

const NEW_PROFILE = {
  id: USER.id,
  display_name: null,
  experience_level: null,
  goal: null,
  daily_goal_minutes: null,
  timezone: "UTC",
  reminder_time: null,
  reminder_auto: true,
  created_at: "2026-12-03T10:00:00+00:00",
};

function handler(overrides: Partial<Parameters<typeof createMeHandler>[0]> = {}) {
  return createMeHandler({
    authenticate: () => Promise.resolve(USER),
    loadMe: (user) => Promise.resolve(toMeResponse(user, NEW_PROFILE, null, null, 0, 0)),
    ...overrides,
  });
}

Deno.test("GET /me returns the documented shape for a new user", async () => {
  const res = await handler()(new Request("http://localhost/me"));
  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(MeResponseSchema.safeParse(body).success, true);
  assertEquals(body, {
    profile: {
      id: USER.id,
      displayName: null,
      experienceLevel: null,
      goal: null,
      dailyGoalMinutes: null,
      timezone: "UTC",
      reminderTime: null,
      reminderAuto: true,
      isGuest: true,
      createdAt: "2026-12-03T10:00:00+00:00",
    },
    streak: { current: 0, longest: 0, lastActiveDate: null, freezes: 0 },
    xp: { total: 0 },
    entitlement: { isPaid: false, plan: "free", expiresAt: null },
    sparks: { balance: 0 },
  });
});

Deno.test("GET /me without a valid token returns UNAUTHORIZED", async () => {
  const res = await handler({
    authenticate: () => Promise.reject(new ApiError("UNAUTHORIZED", "Sign in to continue.")),
  })(new Request("http://localhost/me"));
  assertEquals(res.status, 401);
  assertEquals(await res.json(), {
    error: { code: "UNAUTHORIZED", message: "Sign in to continue.", details: {} },
  });
});

Deno.test("GET /me rejects unknown query parameters", async () => {
  const res = await handler()(new Request("http://localhost/me?debug=1"));
  assertEquals(res.status, 400);
  assertEquals((await res.json()).error.code, "VALIDATION_ERROR");
});

Deno.test("Other methods are rejected with the standard error format", async () => {
  const res = await handler()(new Request("http://localhost/me", { method: "POST", body: "{}" }));
  assertEquals(res.status, 405);
  assertEquals((await res.json()).error.code, "NOT_FOUND");
});

Deno.test("Unexpected failures become INTERNAL without leaking details", async () => {
  const original = console.error;
  console.error = () => {};
  try {
    const res = await handler({
      loadMe: () => Promise.reject(new Error("connection refused at 10.0.0.1")),
    })(new Request("http://localhost/me"));
    assertEquals(res.status, 500);
    assertEquals(await res.json(), {
      error: { code: "INTERNAL", message: "Something went wrong.", details: {} },
    });
  } finally {
    console.error = original;
  }
});

Deno.test("An invalid response shape is never sent", async () => {
  const original = console.error;
  console.error = () => {};
  try {
    const res = await handler({
      // deno-lint-ignore no-explicit-any
      loadMe: () => Promise.resolve({ profile: {} } as any),
    })(new Request("http://localhost/me"));
    assertEquals(res.status, 500);
  } finally {
    console.error = original;
  }
});

Deno.test("Spark balance, XP, streak, and entitlement are mapped", () => {
  const me = toMeResponse(
    { id: USER.id, isAnonymous: false },
    { ...NEW_PROFILE, reminder_time: "19:00:00", daily_goal_minutes: 10 },
    { current: 4, longest: 9, last_active_date: "2026-12-02", freezes: 1 },
    { is_paid: true, plan: "lifetime", expires_at: null },
    120,
    -3,
  );
  assertEquals(me.profile.reminderTime, "19:00");
  assertEquals(me.profile.isGuest, false);
  assertEquals(me.streak, { current: 4, longest: 9, lastActiveDate: "2026-12-02", freezes: 1 });
  assertEquals(me.xp.total, 120);
  assertEquals(me.sparks.balance, -3);
  assertEquals(me.entitlement, { isPaid: true, plan: "lifetime", expiresAt: null });
  assertEquals(MeResponseSchema.safeParse(me).success, true);
});

Deno.test("toHourMinute trims seconds", () => {
  assertEquals(toHourMinute("07:30:00"), "07:30");
  assertEquals(toHourMinute(null), null);
});
