// Lesson tags and plan templates for tailored plans (docs/04-curriculum.md, Tailored plans).
//
// content/plans.json is the source. The app bundles a byte-for-byte copy, and the backend gets a
// catalog with titles, so POST /ai/plan can only ever suggest units and lessons that exist.
import { readFile } from "node:fs/promises";
import path from "node:path";
import { z } from "zod";
import { readAuthoredContent } from "./pack.ts";

/** The app decodes these as `PlanTopic` (ios/LearnKit/Models/Plan), so a new topic needs a case there too. */
export const TOPICS = [
  "web",
  "agents",
  "systemDesign",
  "data",
  "computerScience",
  "git",
  "operations",
  "security",
  "aiFeatures",
] as const;
export const GOALS = ["buildApp", "codeWithAgents", "designSystems", "learnFoundations"] as const;

export const PlansSchema = z.strictObject({
  version: z.literal(1),
  units: z.record(
    z.string(),
    z.strictObject({
      topic: z.enum(TOPICS),
      /** Units that come earlier in every plan that has this one. */
      needs: z.array(z.string()),
      /** Lesson id to level: 1 basics, 2 everyday use, 3 deep. */
      levels: z.record(z.string(), z.number().int().min(1).max(3)),
    }),
  ),
  /** Units that start every plan of a learner who has built nothing yet, in order. */
  fromZeroUnitIds: z.array(z.string()),
  templates: z.array(
    z.strictObject({
      goal: z.enum(GOALS),
      /** The plan's units in order. */
      unitIds: z.array(z.string()).min(1),
      /** Units of `unitIds` that only learners who have shipped software get. */
      experiencedUnitIds: z.array(z.string()),
    }),
  ),
});

export type Plans = z.infer<typeof PlansSchema>;

export interface PlanUnit {
  id: string;
  title: string;
  lessonIds: string[];
}

/** Everything wrong with the tags and templates, in plain words. Empty when valid. */
export function planProblems(plans: Plans, units: PlanUnit[]): string[] {
  const problems: string[] = [];
  const known = new Set(units.map((u) => u.id));
  for (const unit of units) {
    const tags = plans.units[unit.id];
    if (!tags) {
      problems.push(`unit ${unit.id} is missing: add its topic, needs, and lesson levels`);
      continue;
    }
    for (const id of unit.lessonIds) {
      if (tags.levels[id] === undefined) problems.push(`lesson ${id} has no level: add it to "levels" of ${unit.id}`);
    }
    for (const id of Object.keys(tags.levels)) {
      if (!unit.lessonIds.includes(id)) problems.push(`${unit.id} has a level for ${id}, which is not in the unit`);
    }
  }
  for (const [id, tags] of Object.entries(plans.units)) {
    if (!known.has(id)) problems.push(`unit ${id} does not exist in content/units`);
    for (const need of tags.needs) {
      if (!plans.units[need]) problems.push(`unit ${id} needs ${need}, which does not exist`);
    }
    if (needsItself(plans, id)) problems.push(`unit ${id} needs itself, directly or through other units`);
  }
  for (const goal of GOALS) {
    const count = plans.templates.filter((t) => t.goal === goal).length;
    if (count !== 1) problems.push(`goal ${goal} has ${count} templates, expected 1`);
  }
  plans.fromZeroUnitIds.forEach((id, i) => {
    if (!plans.units[id]) problems.push(`fromZeroUnitIds has ${id}, which does not exist`);
    for (const need of plans.units[id]?.needs ?? []) {
      if (!plans.fromZeroUnitIds.slice(0, i).includes(need)) problems.push(`fromZeroUnitIds: ${id} needs ${need} before it`);
    }
  });
  for (const t of plans.templates) {
    if (new Set(t.unitIds).size !== t.unitIds.length) problems.push(`template ${t.goal} repeats a unit`);
    for (const id of t.unitIds) {
      if (!plans.units[id]) problems.push(`template ${t.goal} has ${id}, which does not exist`);
    }
    for (const id of plans.fromZeroUnitIds) {
      if (t.unitIds.includes(id)) problems.push(`template ${t.goal} has ${id}, which fromZeroUnitIds already adds`);
    }
    for (const id of t.experiencedUnitIds) {
      if (!t.unitIds.includes(id)) problems.push(`template ${t.goal}: ${id} is in experiencedUnitIds but not in unitIds`);
    }
    // Both versions of the plan (new and experienced learners) must teach a unit's needs first.
    const starter = t.unitIds.filter((id) => !t.experiencedUnitIds.includes(id));
    for (const [version, ids] of [["full", t.unitIds], ["starter", starter]] as const) {
      ids.forEach((id, i) => {
        for (const need of plans.units[id]?.needs ?? []) {
          if (!ids.slice(0, i).includes(need)) {
            problems.push(`template ${t.goal} (${version}): ${id} needs ${need} before it`);
          }
        }
      });
    }
  }
  return problems;
}

function needsItself(plans: Plans, start: string): boolean {
  const seen = new Set<string>();
  const queue = [...(plans.units[start]?.needs ?? [])];
  while (queue.length > 0) {
    const id = queue.pop()!;
    if (id === start) return true;
    if (seen.has(id)) continue;
    seen.add(id);
    queue.push(...(plans.units[id]?.needs ?? []));
  }
  return false;
}

/** What POST /ai/plan knows about the lesson pool. */
export function planCatalog(plans: Plans, units: PlanUnit[], lessonTitles: Map<string, string>) {
  return {
    version: plans.version,
    units: units
      .filter((u) => plans.units[u.id])
      .map((u) => ({
        id: u.id,
        title: u.title,
        topic: plans.units[u.id]!.topic,
        lessons: u.lessonIds.map((id) => ({
          id,
          title: lessonTitles.get(id) ?? "",
          level: plans.units[u.id]!.levels[id] ?? 1,
        })),
      })),
  };
}

export interface PlanFiles {
  /** Byte-for-byte content/plans.json. */
  app: string;
  /** The backend's catalog. */
  backend: string;
}

/** Reads and checks content/plans.json. Throws with every problem at once. */
export async function buildPlanFiles(contentDir: string): Promise<PlanFiles> {
  const text = await readFile(path.join(contentDir, "plans.json"), "utf8");
  const plans = PlansSchema.parse(JSON.parse(text));
  const content = await readAuthoredContent(contentDir);
  const units: PlanUnit[] = [...content.units.values()]
    .map((u) => ({ id: String(u.id), title: String(u.title), lessonIds: (u.lessonIds as string[]) ?? [] }))
    .sort((a, b) => (a.id < b.id ? -1 : 1));
  const problems = planProblems(plans, units);
  if (problems.length > 0) throw new Error(`content/plans.json:\n- ${problems.join("\n- ")}`);
  const titles = new Map(content.lessons.map((l) => [String(l.id), String(l.title)]));
  return { app: text, backend: `${JSON.stringify(planCatalog(plans, units, titles), null, 2)}\n` };
}
