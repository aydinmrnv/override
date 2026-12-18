import { assertEquals } from "jsr:@std/assert@1";
import { addDays, DAILY_POOL, type DailyPool, dailySlot, dayIndex, topPercent } from "./daily-catch.ts";

const POOL: DailyPool = { epoch: "2026-12-01", pools: { hallucination: ["h1", "h2", "h3"], prompt: ["p1", "p2"] } };

Deno.test("day #1 is the epoch and numbers count days", () => {
  assertEquals(dailySlot("2026-12-01", POOL), { date: "2026-12-01", number: 1, kind: "hallucination", itemId: "h1" });
  assertEquals(dailySlot("2026-12-02", POOL), { date: "2026-12-02", number: 2, kind: "prompt", itemId: "p1" });
  assertEquals(dailySlot("2026-12-03", POOL)?.itemId, "h2");
  assertEquals(dailySlot("2027-01-01", POOL)?.number, 32);
});

Deno.test("kinds alternate and each pool starts over at its end", () => {
  const ids = Array.from({ length: 8 }, (_, i) => dailySlot(addDays("2026-12-01", i), POOL)?.itemId);
  assertEquals(ids, ["h1", "p1", "h2", "p2", "h3", "p1", "h1", "p2"]);
});

Deno.test("an empty pool is skipped, so every day uses the other kind", () => {
  const only: DailyPool = { epoch: "2026-12-01", pools: { hallucination: ["h1", "h2"], prompt: [] } };
  const kinds = Array.from({ length: 4 }, (_, i) => dailySlot(addDays("2026-12-01", i), only));
  assertEquals(kinds.map((s) => s?.kind), ["hallucination", "hallucination", "hallucination", "hallucination"]);
  assertEquals(kinds.map((s) => s?.itemId), ["h1", "h2", "h1", "h2"]);
});

Deno.test("dates before the epoch, invalid dates, and empty pools have no puzzle", () => {
  assertEquals(dailySlot("2026-11-30", POOL), null);
  assertEquals(dailySlot("2026-02-30", POOL), null);
  assertEquals(dailySlot("yesterday", POOL), null);
  assertEquals(dailySlot("2026-12-05", { epoch: "2026-12-01", pools: { hallucination: [], prompt: [] } }), null);
});

Deno.test("day rollover: consecutive dates across month and year ends get consecutive numbers", () => {
  for (const [a, b] of [["2026-12-31", "2027-01-01"], ["2027-02-28", "2027-03-01"], ["2028-02-28", "2028-02-29"]]) {
    assertEquals(addDays(a, 1), b);
    assertEquals(dailySlot(b, POOL)!.number - dailySlot(a, POOL)!.number, 1);
  }
  assertEquals(dayIndex("2027-01-01")! - dayIndex("2026-12-31")!, 1);
});

Deno.test("topPercent: fastest is Top 1%, slowest is Top 100%, never outside 1 to 100", () => {
  assertEquals(topPercent(0, 1), 100);
  assertEquals(topPercent(0, 200), 1);
  assertEquals(topPercent(199, 200), 100);
  assertEquals(topPercent(11, 100), 12);
  assertEquals(topPercent(0, 0), 1);
  assertEquals(topPercent(50, 10), 100);
});

Deno.test("the backend pool is the repo's content/daily-catch.json", async () => {
  const repo = JSON.parse(await Deno.readTextFile(new URL("../../../../content/daily-catch.json", import.meta.url)));
  assertEquals(repo, DAILY_POOL);
});

Deno.test("every pool item is a published Spot the Hallucination with exactly one made-up claim", async () => {
  for (const id of DAILY_POOL.pools.hallucination) {
    const url = new URL(`../../../../content/exercises/static/${id}.json`, import.meta.url);
    const item = JSON.parse(await Deno.readTextFile(url));
    assertEquals(item.type, "spotHallucination", id);
    assertEquals(item.payload.hallucinationSpanIds.length, 1, id);
  }
  assertEquals(new Set(DAILY_POOL.pools.hallucination).size, DAILY_POOL.pools.hallucination.length, "no duplicates");
});
