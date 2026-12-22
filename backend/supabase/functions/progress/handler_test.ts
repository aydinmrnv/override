import { assertEquals } from "jsr:@std/assert@1";
import { ApiError } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import { effectiveStreak, type SyncRequest, SyncResponseSchema, toSqlEvent } from "../_shared/schemas/progress.ts";
import { createProgressHandler, type ProgressDeps } from "./handler.ts";
import { latestPerLesson } from "./load.ts";

const USER: AuthUser = { id: "6f1c1a2e-3b4d-4c5e-8f90-112233445566", isAnonymous: true };
const URL_SYNC = "http://localhost/functions/v1/progress/sync";
const URL_MERGE = "http://localhost/functions/v1/progress/merge-guest";
const GUEST: AuthUser = { id: "7f1c1a2e-3b4d-4c5e-8f90-112233445566", isAnonymous: true };
const SIGNED_IN: AuthUser = { id: "8f1c1a2e-3b4d-4c5e-8f90-112233445566", isAnonymous: false };
const RESPONSE = {
  streak: { current: 1, longest: 1, lastActiveDate: "2026-12-17", freezes: 0 },
  xp: { total: 60 },
  sparks: { balance: 10 },
};

const RESTORED = {
  lessons: [{ lessonId: "s01-l01", completedAt: "2026-12-17T08:00:00.000Z", xp: 60, accuracy: 0.8 }],
  streak: RESPONSE.streak,
  xp: { total: 60 },
  dailyGoalMinutes: 10,
};

const lesson = {
  kind: "lesson_complete",
  clientEventId: "0b6f1b7e-0d4e-4b0a-9a51-2f8f6f4b8c11",
  occurredAt: "2026-12-17T08:00:00Z",
  lessonId: "u1-l1",
  xp: 60,
  accuracy: 0.8,
  isReplay: false,
};
const attempt = {
  kind: "exercise_attempt",
  clientEventId: "1b6f1b7e-0d4e-4b0a-9a51-2f8f6f4b8c11",
  occurredAt: "2026-12-17T07:59:00Z",
  exerciseId: "u1-l1-e1",
  type: "multiple_choice",
  correct: true,
  timeMs: 4200,
};

function handler(overrides: Partial<ProgressDeps> = {}, seen: SyncRequest[] = []) {
  return createProgressHandler({
    authenticate: () => Promise.resolve(USER),
    userForToken: () => Promise.resolve(GUEST),
    mergeGuest: () => Promise.resolve({ merged: true, lessons: 2, xp: 20 }),
    restore: () => Promise.resolve(RESTORED),
    deleteUser: () => Promise.resolve(),
    sync: (_user, body) => {
      seen.push(body);
      return Promise.resolve(RESPONSE);
    },
    ...overrides,
  });
}

function post(body: unknown, url = URL_SYNC): Request {
  return new Request(url, { method: "POST", body: typeof body === "string" ? body : JSON.stringify(body) });
}

Deno.test("POST /progress/sync passes valid events and returns the new totals", async () => {
  const seen: SyncRequest[] = [];
  const res = await handler({}, seen)(post({ events: [lesson, attempt] }));
  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(SyncResponseSchema.safeParse(body).success, true);
  assertEquals(body, RESPONSE);
  assertEquals(seen[0].events.length, 2);
});

Deno.test("invalid bodies are VALIDATION_ERROR and never reach the database", async () => {
  const seen: SyncRequest[] = [];
  const cases: unknown[] = [
    "not json",
    {},
    { events: [] },
    { events: [{ ...lesson, xp: 501 }] },
    { events: [{ ...lesson, clientEventId: "nope" }] },
    { events: [{ ...lesson, extra: 1 }] },
    { events: [{ ...lesson, kind: "streak_set" }] },
    { events: [lesson, { ...attempt, clientEventId: lesson.clientEventId }] },
    {
      events: [{
        kind: "xp",
        clientEventId: attempt.clientEventId,
        occurredAt: lesson.occurredAt,
        amount: 5,
        reason: "Bad Reason",
      }],
    },
    { events: Array.from({ length: 201 }, () => ({ ...lesson, clientEventId: crypto.randomUUID() })) },
    { events: [lesson], streak: 100 },
  ];
  for (const body of cases) {
    const res = await handler({}, seen)(post(body));
    assertEquals(res.status, 400, JSON.stringify(body).slice(0, 80));
    assertEquals((await res.json()).error.code, "VALIDATION_ERROR");
  }
  assertEquals(seen.length, 0);
});

Deno.test("GET /progress returns the learner's own progress", async () => {
  const seen: string[] = [];
  const res = await handler({
    restore: (user) => {
      seen.push(user.id);
      return Promise.resolve(RESTORED);
    },
  })(new Request("http://localhost/functions/v1/progress"));
  assertEquals(res.status, 200);
  assertEquals(await res.json(), RESTORED);
  assertEquals(seen, [USER.id]);

  const unauth = await handler({ authenticate: () => Promise.reject(new ApiError("UNAUTHORIZED", "Sign in.")) })(
    new Request("http://localhost/functions/v1/progress"),
  );
  assertEquals(unauth.status, 401);
});

Deno.test("latestPerLesson keeps one completion per lesson, newest first", () => {
  const row = (lesson_id: string, completed_at: string, xp: number) => ({ lesson_id, completed_at, xp, accuracy: 1 });
  assertEquals(
    latestPerLesson([
      row("a", "2026-12-15T08:00:00+00:00", 60),
      row("b", "2026-12-16T08:00:00+00:00", 40),
      row("a", "2026-12-17T08:00:00.5+00:00", 30),
    ]),
    [
      { lessonId: "a", completedAt: "2026-12-17T08:00:00.500Z", xp: 30, accuracy: 1 },
      { lessonId: "b", completedAt: "2026-12-16T08:00:00.000Z", xp: 40, accuracy: 1 },
    ],
  );
});

Deno.test("auth, method, and path errors use the standard format", async () => {
  const unauth = await handler({ authenticate: () => Promise.reject(new ApiError("UNAUTHORIZED", "Sign in.")) })(
    post({ events: [lesson] }),
  );
  assertEquals(unauth.status, 401);
  assertEquals((await unauth.json()).error.code, "UNAUTHORIZED");

  const get = await handler()(new Request(URL_SYNC));
  assertEquals(get.status, 405);
  const other = await handler()(post({ events: [lesson] }, "http://localhost/functions/v1/progress/nope"));
  assertEquals(other.status, 404);
});

Deno.test("toSqlEvent maps each kind to the snake_case record", () => {
  assertEquals(toSqlEvent({ ...lesson, kind: "lesson_complete" }), {
    kind: "lesson_complete",
    client_event_id: lesson.clientEventId,
    occurred_at: lesson.occurredAt,
    lesson_id: "u1-l1",
    xp: 60,
    accuracy: 0.8,
    is_replay: false,
  });
  assertEquals(toSqlEvent({ ...attempt, kind: "exercise_attempt" }).exercise_type, "multiple_choice");
  assertEquals(
    toSqlEvent({ kind: "seen_item", clientEventId: lesson.clientEventId, occurredAt: lesson.occurredAt, itemId: "h-1" })
      .item_id,
    "h-1",
  );
});

Deno.test("effectiveStreak shows 0 once missed days exceed the freezes", () => {
  assertEquals(effectiveStreak(5, null, 0, "2026-12-17"), 0);
  assertEquals(effectiveStreak(5, "2026-12-17", 0, "2026-12-17"), 5, "active today");
  assertEquals(effectiveStreak(5, "2026-12-16", 0, "2026-12-17"), 5, "active yesterday, today still open");
  assertEquals(effectiveStreak(5, "2026-12-15", 0, "2026-12-17"), 0, "one missed day, no freeze");
  assertEquals(effectiveStreak(5, "2026-12-15", 1, "2026-12-17"), 5, "one missed day, one freeze");
  assertEquals(effectiveStreak(5, "2026-11-30", 1, "2026-12-02"), 5, "across a month end");
});

function merge(body: unknown, overrides: Partial<ProgressDeps> = {}) {
  return handler({ authenticate: () => Promise.resolve(SIGNED_IN), ...overrides })(
    new Request(URL_MERGE, { method: "POST", body: typeof body === "string" ? body : JSON.stringify(body) }),
  );
}

Deno.test("merge-guest moves the guest's progress, then deletes the guest", async () => {
  const calls: string[] = [];
  const res = await merge({ guestAccessToken: "guest-token" }, {
    userForToken: (token) => {
      calls.push(`token:${token}`);
      return Promise.resolve(GUEST);
    },
    mergeGuest: (guest, target) => {
      calls.push(`merge:${guest.id}->${target.id}`);
      return Promise.resolve({ merged: true, lessons: 2, xp: 20 });
    },
    deleteUser: (user) => {
      calls.push(`delete:${user.id}`);
      return Promise.resolve();
    },
  });
  assertEquals(res.status, 200);
  assertEquals(await res.json(), { merged: true, lessons: 2, xp: 20 });
  assertEquals(calls, ["token:guest-token", `merge:${GUEST.id}->${SIGNED_IN.id}`, `delete:${GUEST.id}`]);
});

Deno.test("merge-guest refuses anything but a different guest, and guests as the target", async () => {
  const cases: [string, Partial<ProgressDeps>, unknown][] = [
    ["target is a guest", { authenticate: () => Promise.resolve(GUEST) }, { guestAccessToken: "t" }],
    ["source is signed in", { userForToken: () => Promise.resolve({ ...SIGNED_IN, id: GUEST.id }) }, {
      guestAccessToken: "t",
    }],
    ["same user", { userForToken: () => Promise.resolve({ ...SIGNED_IN, isAnonymous: true }) }, {
      guestAccessToken: "t",
    }],
    ["bad token", { userForToken: () => Promise.reject(new Error("bad")) }, { guestAccessToken: "t" }],
    ["missing token", {}, {}],
    ["unknown field", {}, { guestAccessToken: "t", userId: GUEST.id }],
    ["not JSON", {}, "nope"],
  ];
  for (const [name, overrides, body] of cases) {
    let merged = false;
    const res = await merge(body, {
      ...overrides,
      mergeGuest: () => {
        merged = true;
        return Promise.resolve({ merged: true, lessons: 0, xp: 0 });
      },
    });
    assertEquals(res.status, 400, name);
    assertEquals((await res.json()).error.code, "VALIDATION_ERROR", name);
    assertEquals(merged, false, name);
  }
});
