// The Daily Catch schedule (docs/14-gamification.md, Daily Catch). Internal names keep `daily_bug`.
//
// Every day has one item, the same for everyone. The schedule is a pure function of the date and
// the pool in `./content/daily-catch.json` (the source of truth; the app bundles a copy, kept
// equal by an app test), so the app can show the same puzzle offline. A row in `daily_bugs` for a date overrides
// the computed item, so a reviewer can swap a day without a deploy.
import pool from "./content/daily-catch.json" with { type: "json" };

export type DailyKind = "hallucination" | "prompt";

export interface DailyPool {
  /** Day #1 ("YYYY-MM-DD"). */
  epoch: string;
  pools: Record<DailyKind, string[]>;
}

export interface DailySlot {
  date: string;
  number: number;
  kind: DailyKind;
  itemId: string;
}

export const DAILY_POOL: DailyPool = pool as DailyPool;

/** The rotation order. Kinds with an empty pool are skipped (no verified items yet). */
const KIND_ORDER: DailyKind[] = ["hallucination", "prompt"];

const DAY_MS = 86_400_000;

/** Parses "YYYY-MM-DD" to a UTC day count, or null when it is not a real date. */
export function dayIndex(date: string): number | null {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(date);
  if (!match) return null;
  const [y, m, d] = [Number(match[1]), Number(match[2]), Number(match[3])];
  const ms = Date.UTC(y, m - 1, d);
  const back = new Date(ms);
  if (back.getUTCFullYear() !== y || back.getUTCMonth() !== m - 1 || back.getUTCDate() !== d) return null;
  return Math.round(ms / DAY_MS);
}

/** "YYYY-MM-DD" for a UTC day count. */
export function dateForIndex(index: number): string {
  return new Date(index * DAY_MS).toISOString().slice(0, 10);
}

/** The date `days` after `date` (earlier when negative). */
export function addDays(date: string, days: number): string {
  const index = dayIndex(date);
  if (index === null) throw new Error(`invalid date ${date}`);
  return dateForIndex(index + days);
}

/**
 * The Daily Catch for `date`: number (#1 is the epoch), kind, and item. Kinds alternate in
 * `KIND_ORDER`; each kind walks its pool in order and starts over at the end. Returns null for
 * dates before the epoch or when every pool is empty.
 */
export function dailySlot(date: string, source: DailyPool = DAILY_POOL): DailySlot | null {
  const index = dayIndex(date);
  const epoch = dayIndex(source.epoch);
  if (index === null || epoch === null || index < epoch) return null;
  const kinds = KIND_ORDER.filter((k) => (source.pools[k] ?? []).length > 0);
  if (kinds.length === 0) return null;
  const offset = index - epoch;
  const kind = kinds[offset % kinds.length];
  const items = source.pools[kind];
  const itemId = items[Math.floor(offset / kinds.length) % items.length];
  return { date, number: offset + 1, kind, itemId };
}

/**
 * "Top N%" for a solve time among everyone who solved that day: the share of solvers at least as
 * fast as `timeMs`, rounded up, from 1 to 100. `fasterCount` excludes the learner.
 */
export function topPercent(fasterCount: number, solvedCount: number): number {
  if (solvedCount <= 0) return 1;
  const rank = Math.min(fasterCount + 1, solvedCount);
  return Math.min(100, Math.max(1, Math.ceil((rank * 100) / solvedCount)));
}
