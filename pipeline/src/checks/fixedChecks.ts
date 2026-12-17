// Deterministic checks on AI output text (docs/12-data-models.md, "Fixed checks").
// Shared by recorded-run thresholds now and by Prompt Duel requirement checks later,
// so the backend and the app can mirror these rules exactly.
import type { FixedCheck } from "../schemas.ts";

const BULLET = /^\s*(?:[-*•]|\d+[.)])\s+\S/;

export const countBullets = (text: string) => text.split("\n").filter((l) => BULLET.test(l)).length;
export const countWords = (text: string) => text.trim().split(/\s+/).filter(Boolean).length;
export const countLines = (text: string) => text.split("\n").filter((l) => l.trim() !== "").length;

function inRange(n: number, c: { equals?: number; min?: number; max?: number }): boolean {
  if (c.equals !== undefined && n !== c.equals) return false;
  if (c.min !== undefined && n < c.min) return false;
  if (c.max !== undefined && n > c.max) return false;
  return true;
}

const lower = (s: string) => s.toLowerCase();

/** Strips one Markdown code fence around JSON, since models often add one. */
function unfence(text: string): string {
  const m = text.trim().match(/^```(?:json)?\s*\n([\s\S]*?)\n```$/);
  return m ? m[1]! : text.trim();
}

export function runFixedCheck(check: FixedCheck, text: string): boolean {
  switch (check.kind) {
    case "bulletCount":
      return inRange(countBullets(text), check);
    case "wordCount":
      return inRange(countWords(text), check);
    case "lineCount":
      return inRange(countLines(text), check);
    case "includesAll":
      return check.values.every((v) => lower(text).includes(lower(v)));
    case "includesAny":
      return check.values.some((v) => lower(text).includes(lower(v)));
    case "excludesAll":
      return check.values.every((v) => !lower(text).includes(lower(v)));
    case "matchesPattern":
      return new RegExp(check.pattern, "u").test(text);
    case "validJSON": {
      try {
        const value: unknown = JSON.parse(unfence(text));
        if (!check.requiredKeys) return true;
        return typeof value === "object" && value !== null && !Array.isArray(value) && check.requiredKeys.every((k) => Object.hasOwn(value, k));
      } catch {
        return false;
      }
    }
    case "endsWithQuestion":
      return text.trim().endsWith("?");
  }
}

/** True when the output passes every check. */
export const passesAll = (checks: FixedCheck[], text: string) => checks.every((c) => runFixedCheck(c, text));
