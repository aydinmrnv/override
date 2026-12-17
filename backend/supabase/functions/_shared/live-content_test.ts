import { assert, assertEquals, assertThrows } from "jsr:@std/assert@1";
import { bundledCatalog, catalogFrom, rubricItems } from "./live-content.ts";
import { runChecks } from "./checks.ts";

Deno.test("the bundled live content is valid", () => {
  const goal = bundledCatalog().promptDuelGoal("goal_email_bullets");
  assert(goal);
  assertEquals(rubricItems(goal)[0].id, "k1");
  assertEquals(bundledCatalog().promptDuelGoal("nope"), undefined);
  assert(bundledCatalog().teachItBack("tib_u01_0001"));
  assert(bundledCatalog().explain("sh_u05_0001"));
});

Deno.test("a good answer to the sample goal passes every requirement, a lazy one does not", () => {
  const goal = bundledCatalog().promptDuelGoal("goal_email_bullets")!;
  const good =
    "- Final photos due Friday, March 6\n- Dana shares the product list today\n- Price changes to Sam by Wednesday";
  assert(runChecks(goal.requirements, good).every((r) => r.passed));
  const lazy = "The email is about the spring catalog and some deadlines that changed recently for the team.";
  assertEquals(runChecks(goal.requirements, lazy).map((r) => r.passed), [false, true, false]);
});

Deno.test("invalid definitions are rejected", () => {
  const goal = structuredClone(bundledCatalog().promptDuelGoal("goal_email_bullets")!);
  const tib = structuredClone(bundledCatalog().teachItBack("tib_u01_0001")!);
  const base = { formatVersion: 1, teachItBack: [tib], explain: [] };
  assertThrows(() => catalogFrom({ ...base, promptDuel: [goal, goal] }));
  assertThrows(() => catalogFrom({ ...base, promptDuel: [goal], teachItBack: [tib, tib] }));
  assertThrows(() => catalogFrom({ ...base, promptDuel: [goal], teachItBack: [{ ...tib, keyIdeas: [] }] }));
  assertThrows(() => catalogFrom({ ...base, promptDuel: [{ ...goal, maxPromptChars: 900 }] }));
  assertThrows(() => catalogFrom({ ...base, promptDuel: [{ ...goal, requirements: [] }] }));
  assertThrows(() =>
    catalogFrom({
      formatVersion: 1,
      promptDuel: [{ ...goal, source: [{ id: "e1", text: "x".repeat(1501), role: "source" }] }],
    })
  );
});
