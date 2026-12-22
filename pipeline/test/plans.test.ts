import { readFile } from "node:fs/promises";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { buildPlanFiles, planProblems, type Plans, type PlanUnit } from "../src/plans.ts";
import { REPO_ROOT } from "./helpers.ts";

const UNITS: PlanUnit[] = [
  { id: "a", title: "A", lessonIds: ["a-1", "a-2"] },
  { id: "b", title: "B", lessonIds: ["b-1"] },
];

function plans(): Plans {
  const template = (goal: Plans["templates"][number]["goal"]) => ({
    goal,
    unitIds: ["a", "b"],
    experiencedUnitIds: [],
  });
  return {
    version: 1,
    units: {
      a: { topic: "web", needs: [], levels: { "a-1": 1, "a-2": 2 } },
      b: { topic: "data", needs: ["a"], levels: { "b-1": 1 } },
    },
    fromZeroUnitIds: [],
    templates: [
      template("buildApp"),
      template("codeWithAgents"),
      template("designSystems"),
      template("learnFoundations"),
    ],
  };
}

describe("plan tags and templates", () => {
  it("content/plans.json is valid and its copies are up to date", async () => {
    const files = await buildPlanFiles(path.join(REPO_ROOT, "content"));
    expect(await readFile(path.join(REPO_ROOT, "ios/LearnApp/Resources/plans.json"), "utf8")).toBe(files.app);
    const catalog = path.join(REPO_ROOT, "backend/supabase/functions/_shared/content/plan-catalog.json");
    expect(await readFile(catalog, "utf8")).toBe(files.backend);
  });

  it("accepts valid plans", () => {
    expect(planProblems(plans(), UNITS)).toEqual([]);
  });

  it("names a new unit or lesson that has no tags", () => {
    const units = [
      { id: "a", title: "A", lessonIds: ["a-1", "a-2", "a-3"] },
      UNITS[1]!,
      { id: "c", title: "C", lessonIds: ["c-1"] },
    ];
    expect(planProblems(plans(), units)).toEqual([
      'lesson a-3 has no level: add it to "levels" of a',
      "unit c is missing: add its topic, needs, and lesson levels",
    ]);
  });

  it("names tags for lessons and units that are gone", () => {
    const problems = planProblems(plans(), [{ id: "a", title: "A", lessonIds: ["a-1"] }]);
    expect(problems).toContain("a has a level for a-2, which is not in the unit");
    expect(problems).toContain("unit b does not exist in content/units");
  });

  it("rejects a template that teaches a unit before what it needs", () => {
    const p = plans();
    p.templates[0]!.unitIds = ["b", "a"];
    expect(planProblems(p, UNITS)).toContain("template buildApp (full): b needs a before it");
  });

  it("checks the units that start a beginner's plan", () => {
    const p = plans();
    p.fromZeroUnitIds = ["b", "gone"];
    const problems = planProblems(p, UNITS);
    expect(problems).toContain("fromZeroUnitIds: b needs a before it");
    expect(problems).toContain("fromZeroUnitIds has gone, which does not exist");
    expect(problems).toContain("template buildApp has b, which fromZeroUnitIds already adds");
  });

  it("checks the starter version too, where experienced units are left out", () => {
    const p = plans();
    p.templates[1]!.experiencedUnitIds = ["a"];
    expect(planProblems(p, UNITS)).toEqual(["template codeWithAgents (starter): b needs a before it"]);
  });

  it("rejects units that need each other, and a goal without a template", () => {
    const p = plans();
    p.units.a!.needs = ["b"];
    p.templates.pop();
    const problems = planProblems(p, UNITS);
    expect(problems).toContain("unit a needs itself, directly or through other units");
    expect(problems).toContain("goal learnFoundations has 0 templates, expected 1");
  });
});
