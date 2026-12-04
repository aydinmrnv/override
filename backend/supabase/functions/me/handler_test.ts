import { assertEquals } from "jsr:@std/assert@1";
import { ApiError } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import { type MePatch, MePatchSchema, MeResponseSchema } from "../_shared/schemas/me.ts";
import { createMeHandler, MAX_PATCH_BYTES } from "./handler.ts";
import { type ProfileRow, toHourMinute, toMeResponse, toProfileUpdate } from "./load.ts";

const USER: AuthUser = { id: "6f1c1a2e-3b4d-4c5e-8f90-112233445566", isAnonymous: true };
const OTHER_ID = "99999999-9999-4999-8999-999999999999";

const NEW_PROFILE: ProfileRow = {
  id: USER.id,
  display_name: null,
  daily_goal_minutes: null,
  timezone: "UTC",
  reminder_time: null,
  reminder_auto: true,
  created_at: "2026-12-03T10:00:00+00:00",
  shipped_level: null,
  git_level: null,
  ai_tools: null,
  build_goal: null,
  learner_profile: null,
  tool_family: null,
  setup_completed_at: null,
};

const SETUP = {
  shippedLevel: "realUsers",
  gitLevel: "usesIt",
  aiTools: ["aiEditor", "chat"],
  buildGoal: "product",
  learnerProfile: "shipper",
  toolFamily: "editorAndTerminal",
} as const;

function handler(overrides: Partial<Parameters<typeof createMeHandler>[0]> = {}) {
  return createMeHandler({
    authenticate: () => Promise.resolve(USER),
    loadMe: (user) => Promise.resolve(toMeResponse(user, NEW_PROFILE, null, null, 0, 0)),
    updateMe: () => Promise.resolve(),
    ...overrides,
  });
}

function patch(body: unknown): Request {
  return new Request("http://localhost/me", {
    method: "PATCH",
    headers: { "Content-Type": "application/json" },
    body: typeof body === "string" ? body : JSON.stringify(body),
  });
}

async function silenced<T>(fn: () => Promise<T>): Promise<T> {
  const original = console.error;
  console.error = () => {};
  try {
    return await fn();
  } finally {
    console.error = original;
  }
}

// ---------------------------------------------------------------------------
// GET /me
// ---------------------------------------------------------------------------

Deno.test("GET /me returns the documented shape for a new user", async () => {
  const res = await handler()(new Request("http://localhost/me"));
  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(MeResponseSchema.safeParse(body).success, true);
  assertEquals(body, {
    profile: {
      id: USER.id,
      displayName: null,
      dailyGoalMinutes: null,
      timezone: "UTC",
      reminderTime: null,
      reminderAuto: true,
      isGuest: true,
      createdAt: "2026-12-03T10:00:00+00:00",
      shippedLevel: null,
      gitLevel: null,
      aiTools: null,
      buildGoal: null,
      learnerProfile: null,
      toolFamily: null,
      setupCompletedAt: null,
    },
    streak: { current: 0, longest: 0, lastActiveDate: null, freezes: 0 },
    xp: { total: 0 },
    entitlement: { isPaid: false, plan: "free", expiresAt: null },
    sparks: { balance: 0 },
  });
});

Deno.test("GET /me returns the setup answers once set", () => {
  const me = toMeResponse(
    USER,
    {
      ...NEW_PROFILE,
      shipped_level: "prototype",
      git_level: "aiDoesIt",
      ai_tools: ["chat", "appBuilder"],
      build_goal: "website",
      learner_profile: "builder",
      tool_family: "appBuilder",
      setup_completed_at: "2026-12-04T09:00:00+00:00",
    },
    null,
    null,
    0,
    0,
  );
  assertEquals(me.profile.shippedLevel, "prototype");
  assertEquals(me.profile.gitLevel, "aiDoesIt");
  assertEquals(me.profile.aiTools, ["chat", "appBuilder"]);
  assertEquals(me.profile.buildGoal, "website");
  assertEquals(me.profile.learnerProfile, "builder");
  assertEquals(me.profile.toolFamily, "appBuilder");
  assertEquals(me.profile.setupCompletedAt, "2026-12-04T09:00:00+00:00");
  assertEquals(MeResponseSchema.safeParse(me).success, true);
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
  for (const method of ["POST", "PUT"]) {
    const res = await handler()(new Request("http://localhost/me", { method, body: "{}" }));
    assertEquals(res.status, 405);
    assertEquals((await res.json()).error.code, "NOT_FOUND");
  }
});

Deno.test("Unexpected failures become INTERNAL without leaking details", async () => {
  const res = await silenced(() =>
    handler({
      loadMe: () => Promise.reject(new Error("connection refused at 10.0.0.1")),
    })(new Request("http://localhost/me"))
  );
  assertEquals(res.status, 500);
  assertEquals(await res.json(), {
    error: { code: "INTERNAL", message: "Something went wrong.", details: {} },
  });
});

Deno.test("An invalid response shape is never sent", async () => {
  const res = await silenced(() =>
    handler({
      // deno-lint-ignore no-explicit-any
      loadMe: () => Promise.resolve({ profile: {} } as any),
    })(new Request("http://localhost/me"))
  );
  assertEquals(res.status, 500);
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

// ---------------------------------------------------------------------------
// PATCH /me
// ---------------------------------------------------------------------------

Deno.test("PATCH /me writes the caller's own row and returns the full GET /me body", async () => {
  const calls: { user: AuthUser; patch: MePatch }[] = [];
  const res = await handler({
    updateMe: (user, body) => {
      calls.push({ user, patch: body });
      return Promise.resolve();
    },
  })(patch({ ...SETUP, dailyGoalMinutes: 10, timezone: "Europe/Sofia", reminderTime: "19:30", reminderAuto: false }));
  assertEquals(res.status, 200);
  assertEquals(MeResponseSchema.safeParse(await res.json()).success, true);
  assertEquals(calls.length, 1);
  assertEquals(calls[0].user.id, USER.id);
  assertEquals(calls[0].patch.aiTools, ["aiEditor", "chat"]);
});

Deno.test("PATCH /me never takes the user id from the body", async () => {
  let written = false;
  const h = handler({
    updateMe: () => {
      written = true;
      return Promise.resolve();
    },
  });
  for (const body of [{ id: OTHER_ID, ...SETUP }, { userId: OTHER_ID, reminderAuto: true }]) {
    const res = await h(patch(body));
    assertEquals(res.status, 400);
    assertEquals((await res.json()).error.code, "VALIDATION_ERROR");
  }
  assertEquals(written, false);
});

Deno.test("PATCH /me without a valid token returns UNAUTHORIZED and writes nothing", async () => {
  let written = false;
  const res = await handler({
    authenticate: () => Promise.reject(new ApiError("UNAUTHORIZED", "Sign in to continue.")),
    updateMe: () => {
      written = true;
      return Promise.resolve();
    },
  })(patch(SETUP));
  assertEquals(res.status, 401);
  assertEquals(written, false);
});

Deno.test("PATCH /me accepts each documented setup value", () => {
  const valid: Record<string, unknown>[] = [
    { ...SETUP, shippedLevel: "never", gitLevel: "neverHeard", aiTools: ["none"], learnerProfile: "starter" },
    { ...SETUP, shippedLevel: "prototype", gitLevel: "aiDoesIt", aiTools: ["appBuilder"], toolFamily: "appBuilder" },
    { ...SETUP, aiTools: ["chat", "appBuilder", "aiEditor", "terminalAgent"], learnerProfile: "builder" },
    { ...SETUP, buildGoal: "website" },
    { ...SETUP, buildGoal: "mobileApp" },
    { ...SETUP, buildGoal: "workTool" },
    { dailyGoalMinutes: 1 },
    { dailyGoalMinutes: 240 },
    { timezone: "America/New_York" },
    { reminderTime: "00:00" },
    { reminderTime: "23:59" },
    { reminderAuto: true },
  ];
  for (const body of valid) {
    assertEquals(MePatchSchema.safeParse(body).success, true, JSON.stringify(body));
  }
});

Deno.test("PATCH /me rejects invalid values with VALIDATION_ERROR", async () => {
  const invalid: unknown[] = [
    {},
    [],
    null,
    { ...SETUP, shippedLevel: "expert" },
    { ...SETUP, gitLevel: "" },
    { ...SETUP, buildGoal: null },
    { ...SETUP, learnerProfile: "pro" },
    { ...SETUP, toolFamily: "terminal" },
    { ...SETUP, aiTools: [] },
    { ...SETUP, aiTools: ["chat", "chat"] },
    { ...SETUP, aiTools: ["none", "chat"] },
    { ...SETUP, aiTools: ["chat", "cursor"] },
    { ...SETUP, aiTools: "chat" },
    { ...SETUP, aiTools: ["chat", "appBuilder", "aiEditor", "terminalAgent", "chat"] },
    { dailyGoalMinutes: 0 },
    { dailyGoalMinutes: 241 },
    { dailyGoalMinutes: 5.5 },
    { dailyGoalMinutes: "10" },
    { timezone: "Mars/Olympus" },
    { timezone: "" },
    { reminderTime: "24:00" },
    { reminderTime: "7:30" },
    { reminderTime: "19:30:00" },
    { reminderTime: null },
    { reminderAuto: "yes" },
    { experienceLevel: "beginner" },
    { goal: "job" },
    { displayName: "Ada" },
    { setupCompletedAt: "2026-12-04T09:00:00Z" },
  ];
  const h = handler({
    updateMe: () => Promise.reject(new Error("must not write")),
  });
  for (const body of invalid) {
    const res = await h(patch(body));
    assertEquals(res.status, 400, JSON.stringify(body));
    assertEquals((await res.json()).error.code, "VALIDATION_ERROR", JSON.stringify(body));
  }
});

Deno.test("PATCH /me rejects a partial set of setup answers", async () => {
  for (const field of Object.keys(SETUP)) {
    const body: Record<string, unknown> = { ...SETUP };
    delete body[field];
    const res = await handler()(patch(body));
    assertEquals(res.status, 400, field);
    const error = (await res.json()).error;
    assertEquals(error.code, "VALIDATION_ERROR");
    assertEquals(error.details.issues[0].path, field);
  }
  const res = await handler()(patch({ shippedLevel: "never", dailyGoalMinutes: 5 }));
  assertEquals(res.status, 400);
});

Deno.test("PATCH /me rejects malformed and oversized bodies", async () => {
  for (const body of ["", "not json", "{", "x".repeat(MAX_PATCH_BYTES + 1)]) {
    const res = await handler()(patch(body));
    assertEquals(res.status, 400);
    assertEquals((await res.json()).error.code, "VALIDATION_ERROR");
  }
});

Deno.test("toProfileUpdate sets setup_completed_at only when the setup group is written", () => {
  const now = new Date("2026-12-04T09:00:00Z");
  assertEquals(toProfileUpdate({ ...SETUP, aiTools: ["aiEditor", "chat"] }, now), {
    shipped_level: "realUsers",
    git_level: "usesIt",
    ai_tools: ["aiEditor", "chat"],
    build_goal: "product",
    learner_profile: "shipper",
    tool_family: "editorAndTerminal",
    setup_completed_at: "2026-12-04T09:00:00.000Z",
  });
  assertEquals(
    toProfileUpdate(
      { dailyGoalMinutes: 10, timezone: "Europe/Sofia", reminderTime: "19:30", reminderAuto: false },
      now,
    ),
    { daily_goal_minutes: 10, timezone: "Europe/Sofia", reminder_time: "19:30", reminder_auto: false },
  );
});
