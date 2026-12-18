import { assertEquals } from "jsr:@std/assert@1";
import type { AuthUser } from "../_shared/auth.ts";
import { type DailySlot, dailySlot } from "../_shared/daily-catch.ts";
import {
  DailyArchiveResponseSchema,
  DailyBugResponseSchema,
  DailyResultResponseSchema,
} from "../_shared/schemas/daily-bug.ts";
import { acceptsResultDate, createDailyBugHandler, type DailyBugDeps, type StoredResult } from "./handler.ts";

const USER: AuthUser = { id: "6f1c1a2e-3b4d-4c5e-8f90-112233445566", isAnonymous: true };
const BASE = "http://localhost/functions/v1/daily-bug";

/** A fake store: results keyed by date, first submission wins. */
function handler(opts: { now?: string; timezone?: string; isPaid?: boolean; rows?: DailySlot[] } = {}) {
  const stored = new Map<string, StoredResult>();
  const submitted: DailySlot[] = [];
  const deps: DailyBugDeps = {
    authenticate: () => Promise.resolve(USER),
    learner: () => Promise.resolve({ timezone: opts.timezone ?? "UTC", isPaid: opts.isPaid ?? false }),
    dayRows: (from, to) => Promise.resolve((opts.rows ?? []).filter((r) => r.date >= from && r.date <= to)),
    results: (_user, from, to) => Promise.resolve([...stored.values()].filter((r) => r.date >= from && r.date <= to)),
    submit: (_user, slot, result) => {
      submitted.push(slot);
      const existing = stored.get(slot.date);
      if (existing) return Promise.resolve({ ...existing, alreadySubmitted: true });
      const row = { ...result, date: slot.date, topPercent: result.solved ? 12 : null };
      stored.set(slot.date, row);
      return Promise.resolve({
        solved: row.solved,
        timeMs: row.timeMs,
        topPercent: row.topPercent,
        alreadySubmitted: false,
      });
    },
    now: () => new Date(opts.now ?? "2026-12-18T12:00:00Z"),
  };
  return { handle: createDailyBugHandler(deps), submitted };
}

function post(body: unknown) {
  return new Request(`${BASE}/result`, { method: "POST", body: JSON.stringify(body) });
}

Deno.test("GET /daily-bug returns today's number, kind, and item, unplayed", async () => {
  const res = await handler().handle(new Request(BASE));
  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(DailyBugResponseSchema.safeParse(body).success, true);
  assertEquals(body, { ...dailySlot("2026-12-18"), result: null });
  assertEquals(body.number, 18);
});

Deno.test("day rollover follows the learner's timezone", async () => {
  // 23:30 UTC on the 18th is already the 19th in Tokyo and still the 18th in Los Angeles.
  const now = "2026-12-18T23:30:00Z";
  const tokyo = await (await handler({ now, timezone: "Asia/Tokyo" }).handle(new Request(BASE))).json();
  const la = await (await handler({ now, timezone: "America/Los_Angeles" }).handle(new Request(BASE))).json();
  assertEquals(tokyo.date, "2026-12-19");
  assertEquals(la.date, "2026-12-18");
  assertEquals(tokyo.number, la.number + 1);
  // A bad stored timezone falls back to UTC.
  const bad = await (await handler({ now, timezone: "Mars/Olympus" }).handle(new Request(BASE))).json();
  assertEquals(bad.date, "2026-12-18");
});

Deno.test("POST /daily-bug/result saves once; a duplicate returns the first result", async () => {
  const { handle } = handler();
  const first = await handle(post({ date: "2026-12-18", solved: true, timeMs: 14_000 }));
  assertEquals(first.status, 200);
  const firstBody = await first.json();
  assertEquals(DailyResultResponseSchema.safeParse(firstBody).success, true);
  assertEquals(firstBody, {
    date: "2026-12-18",
    number: 18,
    kind: "hallucination",
    solved: true,
    timeMs: 14_000,
    topPercent: 12,
    alreadySubmitted: false,
  });

  const again = await (await handle(post({ date: "2026-12-18", solved: true, timeMs: 1_000 }))).json();
  assertEquals(again.alreadySubmitted, true);
  assertEquals(again.timeMs, 14_000);

  const today = await (await handle(new Request(BASE))).json();
  assertEquals(today.result, { solved: true, timeMs: 14_000, topPercent: 12 });
});

Deno.test("results for yesterday (played offline) are accepted; older or later ones are not", async () => {
  const { handle } = handler();
  assertEquals((await handle(post({ date: "2026-12-17", solved: false, timeMs: null }))).status, 200);
  assertEquals((await handle(post({ date: "2026-12-19", solved: true, timeMs: 5 }))).status, 200);
  const old = await handle(post({ date: "2026-12-16", solved: true, timeMs: 5 }));
  assertEquals(old.status, 400);
  assertEquals((await old.json()).error.code, "VALIDATION_ERROR");
  assertEquals(acceptsResultDate("2027-01-01", "2026-12-31"), true);
  assertEquals(acceptsResultDate("2027-01-02", "2026-12-31"), false);
});

Deno.test("invalid result bodies are refused with VALIDATION_ERROR", async () => {
  const { handle, submitted } = handler();
  const bodies = [
    { date: "2026-12-18", solved: true, timeMs: null },
    { date: "2026-12-18", solved: true, timeMs: -1 },
    { date: "2026-12-18", solved: true, timeMs: 3_600_001 },
    { date: "18/12/2026", solved: true, timeMs: 10 },
    { date: "2026-12-18", solved: true, timeMs: 10, extra: 1 },
  ];
  for (const body of bodies) {
    const res = await handle(post(body));
    assertEquals(res.status, 400, JSON.stringify(body));
    assertEquals((await res.json()).error.code, "VALIDATION_ERROR");
  }
  const notJson = await handle(new Request(`${BASE}/result`, { method: "POST", body: "nope" }));
  assertEquals(notJson.status, 400);
  assertEquals(submitted.length, 0);
});

Deno.test("a stored day row overrides the computed schedule", async () => {
  const rows: DailySlot[] = [{ date: "2026-12-18", number: 18, kind: "prompt", itemId: "pbp_override" }];
  const { handle, submitted } = handler({ rows });
  const body = await (await handle(new Request(BASE))).json();
  assertEquals(body.itemId, "pbp_override");
  assertEquals(body.kind, "prompt");
  await handle(post({ date: "2026-12-18", solved: true, timeMs: 10 }));
  assertEquals(submitted[0].itemId, "pbp_override");
});

Deno.test("GET /daily-bug/archive is paid only", async () => {
  const res = await handler().handle(new Request(`${BASE}/archive`));
  assertEquals(res.status, 403);
  assertEquals((await res.json()).error.code, "NOT_ENTITLED");
});

Deno.test("the archive lists past days newest first, back to day #1, with results", async () => {
  const { handle } = handler({ isPaid: true });
  await handle(post({ date: "2026-12-17", solved: true, timeMs: 9_000 }));
  const body = await (await handle(new Request(`${BASE}/archive`))).json();
  assertEquals(DailyArchiveResponseSchema.safeParse(body).success, true);
  assertEquals(body.entries.length, 17);
  assertEquals(body.entries[0].date, "2026-12-17");
  assertEquals(body.entries[0].result, { solved: true, timeMs: 9_000, topPercent: 12 });
  assertEquals(body.entries[1].result, null);
  assertEquals(body.entries.at(-1).number, 1);
});

Deno.test("wrong methods and unknown paths use the standard error format", async () => {
  const { handle } = handler();
  const cases: Array<[string, string, number]> = [
    [BASE, "POST", 405],
    [`${BASE}/result`, "GET", 405],
    [`${BASE}/archive`, "POST", 405],
    [`${BASE}/nope`, "GET", 404],
  ];
  for (const [url, method, status] of cases) {
    const res = await handle(new Request(url, { method }));
    assertEquals(res.status, status, `${method} ${url}`);
    assertEquals((await res.json()).error.code, "NOT_FOUND");
  }
  const query = await handle(new Request(`${BASE}?date=2026-01-01`));
  assertEquals(query.status, 400);
});
