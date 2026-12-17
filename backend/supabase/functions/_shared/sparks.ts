// Spark rules that live in code (docs/08-monetization.md, Sparks). The ledger math itself is in
// SQL (migration 20261217000100_spark_grants.sql) so grants and spends are atomic.

export const FREE_DAILY_ALLOWANCE = 10;
export const PAID_MONTHLY_ALLOWANCE = 1_500;
export const UNIT_COMPLETE_BONUS = 10;

/** Streak milestones and their Spark bonus (docs/14-gamification.md). */
export const STREAK_MILESTONE_BONUS: Readonly<Record<number, number>> = { 7: 20, 30: 50, 100: 150 };

/** Bonus for reaching a streak length, or 0 when the length is not a milestone. */
export function streakBonusFor(streakDays: number): number {
  return STREAK_MILESTONE_BONUS[streakDays] ?? 0;
}

/** ref_id for a streak milestone. A streak that breaks and reaches 7 again earns nothing more. */
export function streakBonusRef(streakDays: number): string {
  return `streak-${streakDays}`;
}

/** Falls back to UTC when the stored timezone is not a valid IANA name. */
export function safeTimeZone(timeZone: string): string {
  try {
    new Intl.DateTimeFormat("en-US", { timeZone });
    return timeZone;
  } catch {
    return "UTC";
  }
}

/** The learner's local calendar day ("YYYY-MM-DD") and month ("YYYY-MM") at `now`. */
export function localPeriod(now: Date, timeZone: string): { day: string; month: string } {
  const parts = new Intl.DateTimeFormat("en-CA", {
    timeZone: safeTimeZone(timeZone),
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).formatToParts(now);
  const get = (type: string) => parts.find((p) => p.type === type)?.value ?? "";
  const month = `${get("year")}-${get("month")}`;
  return { day: `${month}-${get("day")}`, month };
}
