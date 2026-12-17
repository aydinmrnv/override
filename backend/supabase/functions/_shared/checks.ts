// Deterministic checks on AI output text (docs/12-data-models.md, "Fixed checks").
// Mirrors pipeline/src/checks/fixedChecks.ts rule for rule, so the pipeline (recorded runs),
// the backend (Prompt Duel requirement checks), and the app agree on every result.
// checks_test.ts runs the same cases as the pipeline's tests.
import { z } from "npm:zod@3.25.76";

const text = z.string().min(1);
const num = z.number().int().nonnegative();

export const FixedCheckSchema = z.discriminatedUnion("kind", [
  z.object({
    id: text,
    label: text,
    kind: z.literal("bulletCount"),
    equals: num.optional(),
    min: num.optional(),
    max: num.optional(),
  }).strict(),
  z.object({ id: text, label: text, kind: z.literal("wordCount"), min: num.optional(), max: num.optional() }).strict(),
  z.object({ id: text, label: text, kind: z.literal("lineCount"), min: num.optional(), max: num.optional() }).strict(),
  z.object({ id: text, label: text, kind: z.literal("includesAll"), values: z.array(text).min(1) }).strict(),
  z.object({ id: text, label: text, kind: z.literal("includesAny"), values: z.array(text).min(1) }).strict(),
  z.object({ id: text, label: text, kind: z.literal("excludesAll"), values: z.array(text).min(1) }).strict(),
  z.object({ id: text, label: text, kind: z.literal("matchesPattern"), pattern: text }).strict(),
  z.object({ id: text, label: text, kind: z.literal("validJSON"), requiredKeys: z.array(text).optional() }).strict(),
  z.object({ id: text, label: text, kind: z.literal("endsWithQuestion") }).strict(),
]);
export type FixedCheck = z.infer<typeof FixedCheckSchema>;

const BULLET = /^\s*(?:[-*•]|\d+[.)])\s+\S/;

export const countBullets = (t: string) => t.split("\n").filter((l) => BULLET.test(l)).length;
export const countWords = (t: string) => t.trim().split(/\s+/).filter(Boolean).length;
export const countLines = (t: string) => t.split("\n").filter((l) => l.trim() !== "").length;

function inRange(n: number, c: { equals?: number; min?: number; max?: number }): boolean {
  if (c.equals !== undefined && n !== c.equals) return false;
  if (c.min !== undefined && n < c.min) return false;
  if (c.max !== undefined && n > c.max) return false;
  return true;
}

const lower = (s: string) => s.toLowerCase();

/** Strips one Markdown code fence around JSON, since models often add one. */
function unfence(t: string): string {
  const m = t.trim().match(/^```(?:json)?\s*\n([\s\S]*?)\n```$/);
  return m ? m[1] : t.trim();
}

export function runFixedCheck(check: FixedCheck, t: string): boolean {
  switch (check.kind) {
    case "bulletCount":
      return inRange(countBullets(t), check);
    case "wordCount":
      return inRange(countWords(t), check);
    case "lineCount":
      return inRange(countLines(t), check);
    case "includesAll":
      return check.values.every((v) => lower(t).includes(lower(v)));
    case "includesAny":
      return check.values.some((v) => lower(t).includes(lower(v)));
    case "excludesAll":
      return check.values.every((v) => !lower(t).includes(lower(v)));
    case "matchesPattern":
      return new RegExp(check.pattern, "u").test(t);
    case "validJSON": {
      try {
        const value: unknown = JSON.parse(unfence(t));
        if (!check.requiredKeys) return true;
        return typeof value === "object" && value !== null && !Array.isArray(value) &&
          check.requiredKeys.every((k) => Object.hasOwn(value, k));
      } catch {
        return false;
      }
    }
    case "endsWithQuestion":
      return t.trim().endsWith("?");
  }
}

export function runChecks(checks: FixedCheck[], t: string): Array<{ id: string; label: string; passed: boolean }> {
  return checks.map((c) => ({ id: c.id, label: c.label, passed: runFixedCheck(c, t) }));
}
