import { assertEquals } from "jsr:@std/assert@1";
import { localPeriod, safeTimeZone, streakBonusFor, streakBonusRef } from "./sparks.ts";

Deno.test("the local day follows the learner's timezone, not UTC", () => {
  // 2026-12-17 23:30 UTC
  const now = new Date("2026-12-17T23:30:00Z");
  assertEquals(localPeriod(now, "UTC"), { day: "2026-12-17", month: "2026-12" });
  // Tokyo is UTC+9: already the 18th.
  assertEquals(localPeriod(now, "Asia/Tokyo"), { day: "2026-12-18", month: "2026-12" });
  // Los Angeles is UTC-8: still the 17th.
  assertEquals(localPeriod(now, "America/Los_Angeles"), { day: "2026-12-17", month: "2026-12" });
});

Deno.test("day boundaries: one second before and at local midnight", () => {
  // Midnight in Berlin (UTC+1 in winter) is 23:00 UTC the day before.
  assertEquals(localPeriod(new Date("2026-12-17T22:59:59Z"), "Europe/Berlin").day, "2026-12-17");
  assertEquals(localPeriod(new Date("2026-12-17T23:00:00Z"), "Europe/Berlin").day, "2026-12-18");
});

Deno.test("month boundaries and half-hour offsets", () => {
  const newYearUTC = new Date("2026-12-31T20:00:00Z");
  // India is UTC+5:30: 01:30 on Jan 1.
  assertEquals(localPeriod(newYearUTC, "Asia/Kolkata"), { day: "2027-01-01", month: "2027-01" });
  assertEquals(localPeriod(newYearUTC, "America/New_York"), { day: "2026-12-31", month: "2026-12" });
});

Deno.test("daylight saving change does not skip or repeat a day", () => {
  // US DST starts 2027-03-14. Noon UTC each day maps to one local day each.
  const days = ["2027-03-13", "2027-03-14", "2027-03-15"].map((d) =>
    localPeriod(new Date(`${d}T12:00:00Z`), "America/New_York").day
  );
  assertEquals(days, ["2027-03-13", "2027-03-14", "2027-03-15"]);
});

Deno.test("an invalid stored timezone falls back to UTC", () => {
  assertEquals(safeTimeZone("Mars/Olympus"), "UTC");
  assertEquals(localPeriod(new Date("2026-12-17T23:30:00Z"), "not a zone").day, "2026-12-17");
});

Deno.test("streak milestone bonuses match docs/08", () => {
  assertEquals([1, 6, 7, 8, 30, 100, 365].map(streakBonusFor), [0, 0, 20, 0, 50, 150, 0]);
  assertEquals(streakBonusRef(30), "streak-30");
});
