import { assertEquals } from "jsr:@std/assert@1";
import { ApiError } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import { MeResponseSchema } from "../_shared/schemas/me.ts";
import { createMeHandler } from "./handler.ts";
import { toHourMinute, toMeResponse, toProfileUpdate } from "./load.ts";
import type { PatchMeBody } from "../_shared/schemas/me.ts";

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
  learning_plan: null,
};

function handler(overrides: Partial<Parameters<typeof createMeHandler>[0]> = {}) {
  return createMeHandler({
    authenticate: () => Promise.resolve(USER),
    loadMe: (user) => Promise.resolve(toMeResponse(user, NEW_PROFILE, null, null, 0, 0)),
    revokeApple: () => Promise.resolve(true),
    deleteUser: () => Promise.resolve(),
    updateProfile: () => Promise.resolve(),
    deleteRevenueCatCustomer: () => Promise.resolve(true),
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
      learningPlan: null,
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
  const res = await handler()(new Request("http://localhost/me", { method: "PUT", body: "{}" }));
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

const SIGNED_IN: AuthUser = { id: USER.id, isAnonymous: false };

function deleteRequest(body?: string): Request {
  return new Request("http://localhost/me", { method: "DELETE", body });
}

Deno.test("DELETE /me revokes Apple, then deletes the user", async () => {
  const calls: string[] = [];
  const res = await handler({
    authenticate: () => Promise.resolve(SIGNED_IN),
    revokeApple: (code) => {
      calls.push(`revoke:${code}`);
      return Promise.resolve(true);
    },
    deleteUser: (user) => {
      calls.push(`delete:${user.id}`);
      return Promise.resolve();
    },
  })(deleteRequest(JSON.stringify({ appleAuthorizationCode: "c0de" })));
  assertEquals(res.status, 200);
  assertEquals(await res.json(), { deleted: true, appleTokenRevoked: true });
  assertEquals(calls, ["revoke:c0de", `delete:${USER.id}`]);
});

Deno.test("DELETE /me still deletes when Apple revocation fails", async () => {
  let deleted = false;
  const res = await handler({
    authenticate: () => Promise.resolve(SIGNED_IN),
    revokeApple: () => Promise.resolve(false),
    deleteUser: () => {
      deleted = true;
      return Promise.resolve();
    },
  })(deleteRequest(JSON.stringify({ appleAuthorizationCode: "c0de" })));
  assertEquals(res.status, 200);
  assertEquals(await res.json(), { deleted: true, appleTokenRevoked: false });
  assertEquals(deleted, true);
});

Deno.test("DELETE /me for a guest needs no body and never calls Apple", async () => {
  let revoked = false;
  let deleted = false;
  const res = await handler({
    revokeApple: () => {
      revoked = true;
      return Promise.resolve(true);
    },
    deleteUser: () => {
      deleted = true;
      return Promise.resolve();
    },
  })(deleteRequest());
  assertEquals(res.status, 200);
  assertEquals(await res.json(), { deleted: true, appleTokenRevoked: false });
  assertEquals(revoked, false);
  assertEquals(deleted, true);
});

Deno.test("DELETE /me rejects unknown fields and bad JSON", async () => {
  const unknown = await handler()(deleteRequest(JSON.stringify({ everything: true })));
  assertEquals(unknown.status, 400);
  assertEquals((await unknown.json()).error.code, "VALIDATION_ERROR");
  const bad = await handler()(deleteRequest("{nope"));
  assertEquals(bad.status, 400);
  assertEquals((await bad.json()).error.code, "VALIDATION_ERROR");
});

Deno.test("DELETE /me without a valid token deletes nothing", async () => {
  let deleted = false;
  const res = await handler({
    authenticate: () => Promise.reject(new ApiError("UNAUTHORIZED", "Sign in to continue.")),
    deleteUser: () => {
      deleted = true;
      return Promise.resolve();
    },
  })(deleteRequest());
  assertEquals(res.status, 401);
  assertEquals(deleted, false);
});

Deno.test("DELETE /me failing to delete returns INTERNAL", async () => {
  const original = console.error;
  console.error = () => {};
  try {
    const res = await handler({ deleteUser: () => Promise.reject(new Error("db down")) })(deleteRequest());
    assertEquals(res.status, 500);
    assertEquals((await res.json()).error.code, "INTERNAL");
  } finally {
    console.error = original;
  }
});

function patch(body: unknown, overrides: Partial<Parameters<typeof createMeHandler>[0]> = {}) {
  return handler(overrides)(
    new Request("http://localhost/me", {
      method: "PATCH",
      body: typeof body === "string" ? body : JSON.stringify(body),
    }),
  );
}

Deno.test("PATCH /me saves the onboarding answers and returns the GET /me shape", async () => {
  const saved: PatchMeBody[] = [];
  const res = await patch(
    { experienceLevel: "weekly", goal: "writing", dailyGoalMinutes: 10, timezone: "America/Los_Angeles" },
    {
      updateProfile: (_user, body) => {
        saved.push(body);
        return Promise.resolve();
      },
    },
  );
  assertEquals(res.status, 200);
  assertEquals(MeResponseSchema.safeParse(await res.json()).success, true);
  assertEquals(saved, [{
    experienceLevel: "weekly",
    goal: "writing",
    dailyGoalMinutes: 10,
    timezone: "America/Los_Angeles",
  }]);
});

Deno.test("PATCH /me rejects unknown fields, bad values, empty bodies, and non-JSON", async () => {
  for (
    const body of [
      { isPaid: true },
      { experienceLevel: "hourly" },
      { goal: "games" },
      { dailyGoalMinutes: 0 },
      { dailyGoalMinutes: 241 },
      { timezone: "Mars/Olympus" },
      { reminderTime: "25:00" },
      {},
      "not json",
    ]
  ) {
    let called = false;
    const res = await patch(body, {
      updateProfile: () => {
        called = true;
        return Promise.resolve();
      },
    });
    assertEquals(res.status, 400, JSON.stringify(body));
    assertEquals((await res.json()).error.code, "VALIDATION_ERROR");
    assertEquals(called, false);
  }
});

Deno.test("PATCH /me without a valid token returns UNAUTHORIZED", async () => {
  const res = await patch({ goal: "work" }, {
    authenticate: () => Promise.reject(new ApiError("UNAUTHORIZED", "Sign in to continue.")),
  });
  assertEquals(res.status, 401);
});

Deno.test("PATCH /me maps only the sent fields to profile columns, null clears", () => {
  assertEquals(toProfileUpdate({ goal: null, reminderTime: "08:30", reminderAuto: false }), {
    goal: null,
    reminder_time: "08:30",
    reminder_auto: false,
  });
  assertEquals(toProfileUpdate({ experienceLevel: "daily" }), { experience_level: "daily" });
});

Deno.test("DELETE /me deletes the RevenueCat customer before the user, and a failure never blocks", async () => {
  for (const rcResult of [true, false]) {
    const calls: string[] = [];
    const original = console.error;
    console.error = () => {};
    try {
      const res = await handler({
        deleteRevenueCatCustomer: (user) => {
          calls.push(`rc:${user.id}`);
          return Promise.resolve(rcResult);
        },
        deleteUser: (user) => {
          calls.push(`user:${user.id}`);
          return Promise.resolve();
        },
      })(new Request("http://localhost/me", { method: "DELETE" }));
      assertEquals(res.status, 200);
    } finally {
      console.error = original;
    }
    assertEquals(calls, [`rc:${USER.id}`, `user:${USER.id}`]);
  }
});

const PLAN = {
  answers: { experience: "usedByOthers", aiUse: "agent", goal: "buildApp", knownTopics: ["web", "git"] },
  units: [{ unitId: "s05", optionalLessonIds: ["s05-l01"] }, { unitId: "s06", optionalLessonIds: [] }],
};

Deno.test("PATCH /me stores a learning plan and rejects a broken one", async () => {
  const saved: PatchMeBody[] = [];
  const deps = {
    updateProfile: (_user: AuthUser, body: PatchMeBody) => {
      saved.push(body);
      return Promise.resolve();
    },
  };
  assertEquals((await patch({ learningPlan: PLAN }, deps)).status, 200);
  assertEquals(saved.length, 1);
  assertEquals(toProfileUpdate(saved[0]), { learning_plan: PLAN });
  assertEquals(toProfileUpdate({ learningPlan: null }), { learning_plan: null });

  for (
    const learningPlan of [
      { ...PLAN, answers: { ...PLAN.answers, goal: "getRich" } },
      { ...PLAN, units: [PLAN.units[0], PLAN.units[0]] },
      { ...PLAN, units: [{ unitId: "<script>", optionalLessonIds: [] }] },
      { ...PLAN, note: "extra" },
    ]
  ) {
    assertEquals((await patch({ learningPlan }, deps)).status, 400);
  }
  assertEquals(saved.length, 1);
});

Deno.test("GET /me returns the plan, and a stored plan in another shape reads as none", () => {
  const me = (learning_plan: unknown) => toMeResponse(USER, { ...NEW_PROFILE, learning_plan }, null, null, 0, 0);
  assertEquals(MeResponseSchema.parse(me(PLAN)).profile.learningPlan?.units.length, 2);
  assertEquals(me({ version: 9 }).profile.learningPlan, null);
});
