import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import { countBullets, countWords, FixedCheckSchema, runChecks, runFixedCheck } from "./checks.ts";

const check = (c: unknown) => FixedCheckSchema.parse({ id: "r1", label: "x", ...(c as object) });

Deno.test("bullets, words, and lines are counted the way the pipeline counts them", () => {
  const text = "- one\n* two\n• three\n1. four\n2) five\nnot a bullet\n-no space";
  assertEquals(countBullets(text), 5);
  assertEquals(countWords("  three  little\nwords "), 3);
  assertEquals(runFixedCheck(check({ kind: "lineCount", min: 2, max: 2 }), "a\n\n b \n"), true);
});

Deno.test("range checks honour equals, min, and max", () => {
  const three = "- a\n- b\n- c";
  assertEquals(runFixedCheck(check({ kind: "bulletCount", equals: 3 }), three), true);
  assertEquals(runFixedCheck(check({ kind: "bulletCount", equals: 2 }), three), false);
  assertEquals(runFixedCheck(check({ kind: "wordCount", max: 5 }), "one two three four five six"), false);
  assertEquals(runFixedCheck(check({ kind: "wordCount", min: 2 }), "one two"), true);
});

Deno.test("text checks are case-insensitive", () => {
  const text = "Photos are due Friday, March 6.";
  assertEquals(runFixedCheck(check({ kind: "includesAll", values: ["photos", "MARCH 6"] }), text), true);
  assertEquals(runFixedCheck(check({ kind: "includesAny", values: ["monday", "friday"] }), text), true);
  assertEquals(runFixedCheck(check({ kind: "excludesAll", values: ["password"] }), text), true);
  assertEquals(runFixedCheck(check({ kind: "excludesAll", values: ["due"] }), text), false);
  assertEquals(runFixedCheck(check({ kind: "matchesPattern", pattern: "March \\d+" }), text), true);
  assertEquals(runFixedCheck(check({ kind: "endsWithQuestion" }), "Is it Friday? "), true);
});

Deno.test("validJSON accepts one code fence and checks required keys", () => {
  const c = check({ kind: "validJSON", requiredKeys: ["name"] });
  assertEquals(runFixedCheck(c, '```json\n{"name": "Ada"}\n```'), true);
  assertEquals(runFixedCheck(c, '{"other": 1}'), false);
  assertEquals(runFixedCheck(c, "[1, 2]"), false);
  assertEquals(runFixedCheck(check({ kind: "validJSON" }), "not json"), false);
});

Deno.test("runChecks keeps ids and labels in order, and bad checks are rejected", () => {
  const checks = [check({ kind: "bulletCount", equals: 1 }), { ...check({ kind: "endsWithQuestion" }), id: "r2" }];
  assertEquals(runChecks(checks, "- only?"), [
    { id: "r1", label: "x", passed: true },
    { id: "r2", label: "x", passed: true },
  ]);
  assertThrows(() => check({ kind: "wordCount", max: -1 }));
  assertThrows(() => check({ kind: "unknown" }));
});
