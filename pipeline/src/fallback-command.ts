// `pnpm content fallback`: writes fallback drafts for live definitions (issue #75).
import { readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { parseArgs } from "node:util";
import { newBatchId, nextItemId, usedIds, writeBatch, type Batch } from "./drafts.ts";
import { buildThePromptFallback, multipleChoiceFallback } from "./fallbacks.ts";
import { exerciseIndex } from "./live-bundle.ts";
import { LIVE_KINDS, readLiveDefinitions, type AuthoredPromptDuelGoal, type AuthoredRubricItem, type ExerciseIndexEntry, type LiveDefinition } from "./live.ts";
import { readAuthoredContent } from "./pack.ts";
import { fileRecordStore } from "./records.ts";
import { loadPinnedModels } from "./runs/models.ts";

type JSONObject = Record<string, unknown>;

export interface FallbackPlan {
  def: LiveDefinition;
  item: JSONObject;
}

/** Builds one draft per definition. Throws with a clear message when a definition lacks what its fallback needs. */
export async function planFallbacks(
  defs: LiveDefinition[],
  ctx: { exercises: Map<string, ExerciseIndexEntry>; exerciseObjects: Map<string, JSONObject>; used: Set<string>; recordsDir: string; repoRoot: string },
): Promise<FallbackPlan[]> {
  const plans: FallbackPlan[] = [];
  const records = fileRecordStore(ctx.recordsDir, ctx.repoRoot);
  const pinned = loadPinnedModels().map((m) => m.id);
  for (const d of defs) {
    const def = LIVE_KINDS[d.kind].schema.parse(d.raw) as AuthoredPromptDuelGoal | AuthoredRubricItem;
    // Explain steps belong to a Spot the Hallucination item: borrow its unit, concepts, and sources.
    const host = d.kind === "explain" ? ctx.exerciseObjects.get(def.id) : undefined;
    const unitId = def.unitId ?? (host?.unitId as string | undefined);
    if (!unitId) throw new Error(`${def.id}: add "unitId" to ${path.relative(ctx.repoRoot, d.file)} so the fallback lands in the right unit`);
    const concepts = def.concepts ?? (host?.concepts as string[] | undefined) ?? [d.kind === "promptDuel" ? "prompt-duel" : "explain-why"];
    const basedOn = def.basedOn ?? (host?.basedOn as unknown[] | undefined) ?? [];
    let item: JSONObject;
    if (d.kind === "promptDuel") {
      const id = nextItemId("btp", unitId, ctx.used);
      const rec = await records.load(def.id);
      item = buildThePromptFallback(def as AuthoredPromptDuelGoal, { id, unitId, concepts, basedOn, record: rec && !("error" in rec) ? rec : undefined, pinned });
    } else {
      const id = nextItemId("mc", unitId, ctx.used);
      item = multipleChoiceFallback(def as AuthoredRubricItem, { id, unitId, concepts, basedOn });
    }
    ctx.used.add(String(item.id));
    plans.push({ def: d, item });
  }
  return plans;
}

export async function fallbackCommand(args: string[], repoRoot: string): Promise<number> {
  const { values } = parseArgs({ args, options: { id: { type: "string", multiple: true }, all: { type: "boolean", default: false } }, strict: true });
  const contentDir = path.join(repoRoot, "content");
  const defs = await readLiveDefinitions(contentDir);
  const exercises = await exerciseIndex(contentDir);
  const ids = values.id ?? [];
  const chosen = defs.filter((d) => {
    const raw = d.raw as { id?: string; fallbackId?: string };
    if (ids.length) return ids.includes(String(raw.id));
    return values.all && !exercises.has(String(raw.fallbackId));
  });
  const missing = ids.filter((id) => !defs.some((d) => (d.raw as { id?: string }).id === id));
  if (missing.length) {
    console.error(`No live definition with id ${missing.join(", ")} in content/live`);
    return 2;
  }
  if (!ids.length && !values.all) {
    console.error("Usage: pnpm content fallback --id <liveId> [--id ...] | --all");
    return 2;
  }
  if (chosen.length === 0) {
    console.log("Every live definition already has its fallback.");
    return 0;
  }
  const content = await readAuthoredContent(contentDir);
  const exerciseObjects = new Map(content.exercises.map((e) => [String(e.id), e]));
  let plans: FallbackPlan[];
  try {
    plans = await planFallbacks(chosen, { exercises, exerciseObjects, used: await usedIds(contentDir, exercises.keys()), recordsDir: path.join(contentDir, "records"), repoRoot });
  } catch (e) {
    console.error(e instanceof Error ? e.message : e);
    return 1;
  }
  const now = new Date();
  const batch: Batch = {
    id: await newBatchId(contentDir, "fallbacks", now),
    createdAt: now.toISOString().replace(/\.\d{3}Z$/, "Z"),
    source: "fallbacks",
    items: plans.map((p) => p.item),
    decisions: Object.fromEntries(plans.map((p) => [String(p.item.id), { status: "pending" as const }])),
  };
  const file = await writeBatch(contentDir, batch);
  // Point each definition at its draft. It stays held until the draft is approved into content/exercises.
  for (const p of plans) {
    const raw = JSON.parse(await readFile(p.def.file, "utf8")) as JSONObject;
    raw.fallbackId = p.item.id;
    await writeFile(p.def.file, JSON.stringify(raw, null, 2) + "\n");
    console.log(`${String(raw.id)} -> ${String(p.item.id)} (${String(p.item.type)})`);
  }
  console.log(`Wrote ${path.relative(repoRoot, file)}. Review it: pnpm content review --batch ${batch.id}`);
  return 0;
}
