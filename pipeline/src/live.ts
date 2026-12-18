// Live exercise definitions (issue #171): Prompt Duel goals, Teach It Back items, and Spot the
// Hallucination Explain steps. Authored in content/live/, verified here, and published to
// backend/supabase/functions/_shared/content/live.json, which the backend grades against.
// live.json is generated, never hand-edited; `pnpm bundle-packs --check` fails when it is stale.
//
// The schemas mirror backend/supabase/functions/_shared/live-content.ts field for field.
import { existsSync } from "node:fs";
import { readdir, readFile } from "node:fs/promises";
import path from "node:path";
import { z } from "zod";
import { PROMPT_DUEL_V2 } from "../../backend/supabase/functions/_shared/ai/prompts/prompt-duel.v2.ts";
import { passesAll } from "./checks/fixedChecks.ts";
import { fail, pass, type CheckResult } from "./checks/types.ts";
import { currentRuns, MIN_MODELS, MIN_RUNS_PER_MODEL, THRESHOLDS, type RecordFile, type RecordStore } from "./records.ts";
import type { RecordJob } from "./runs/prompts.ts";
import { BasedOnSchema, FixedCheckSchema } from "./schemas.ts";

const text = z.string().trim().min(1);
const unique = (xs: string[]) => new Set(xs).size === xs.length;

const promptDuelShape = {
  id: text,
  goal: text,
  source: z.array(z.object({ id: text, text, role: z.literal("source") }).strict()).optional(),
  maxPromptChars: z.int().min(1).max(400),
  chips: z.array(text).nullable(),
  requirements: z
    .array(FixedCheckSchema)
    .min(1)
    .max(8)
    .refine((rs) => unique(rs.map((r) => r.id)), "requirement ids must be unique"),
  rubric: z.object({ keyIdeas: z.array(text).min(1).max(8), version: text }).strict(),
  referencePrompt: text,
  weakPrompts: z.array(text),
  fallbackId: text,
};
const rubricShape = {
  id: text,
  question: text,
  context: z.string().max(1500).optional(),
  referenceExplanation: text,
  keyIdeas: z.array(text).min(1).max(6),
  misconceptions: z.array(text).max(6),
  fallbackId: text,
};
/**
 * Fields only the authored files carry, for generating fallbacks (unit, concepts, sources).
 * They are stripped before publishing, since the backend schema is strict.
 */
const authoringShape = {
  unitId: z.string().min(1).optional(),
  concepts: z.array(z.string().min(1)).min(1).optional(),
  basedOn: z.array(BasedOnSchema).optional(),
};
const sourceCap = (g: { source?: { text: string }[] }) => (g.source ?? []).map((s) => s.text).join("\n").length <= 1500;

/** What the backend accepts (live-content.ts). */
export const PromptDuelGoalSchema = z.object(promptDuelShape).strict().refine(sourceCap, "source is over 1,500 characters");
export type PromptDuelGoal = z.infer<typeof PromptDuelGoalSchema>;
export const RubricItemSchema = z.object(rubricShape).strict();
export type RubricItem = z.infer<typeof RubricItemSchema>;

/** What content/live files may hold: the published fields plus authoring fields. */
export const AuthoredPromptDuelGoalSchema = z.object({ ...promptDuelShape, ...authoringShape }).strict().refine(sourceCap, "source is over 1,500 characters");
export type AuthoredPromptDuelGoal = z.infer<typeof AuthoredPromptDuelGoalSchema>;
export const AuthoredRubricItemSchema = z.object({ ...rubricShape, ...authoringShape }).strict();
export type AuthoredRubricItem = z.infer<typeof AuthoredRubricItemSchema>;

/** Drops the authoring-only fields. */
export function published<T extends { unitId?: unknown; concepts?: unknown; basedOn?: unknown }>(def: T): Omit<T, "unitId" | "concepts" | "basedOn"> {
  const { unitId: _u, concepts: _c, basedOn: _b, ...rest } = def;
  return rest;
}

export interface LiveContent {
  formatVersion: 1;
  promptDuel: PromptDuelGoal[];
  teachItBack: RubricItem[];
  explain: RubricItem[];
}

export const LIVE_KINDS = {
  promptDuel: { dir: "prompt-duel", schema: AuthoredPromptDuelGoalSchema },
  teachItBack: { dir: "teach-it-back", schema: AuthoredRubricItemSchema },
  explain: { dir: "explain", schema: AuthoredRubricItemSchema },
} as const;
export type LiveKind = keyof typeof LIVE_KINDS;

export interface LiveDefinition {
  kind: LiveKind;
  file: string;
  raw: unknown;
}

/** Reads every authored definition under content/live/<kind>/*.json (one definition per file). */
export async function readLiveDefinitions(contentDir: string): Promise<LiveDefinition[]> {
  const out: LiveDefinition[] = [];
  for (const kind of Object.keys(LIVE_KINDS) as LiveKind[]) {
    const dir = path.join(contentDir, "live", LIVE_KINDS[kind].dir);
    if (!existsSync(dir)) continue;
    for (const name of (await readdir(dir)).filter((n) => n.endsWith(".json")).sort()) {
      const file = path.join(dir, name);
      out.push({ kind, file, raw: JSON.parse(await readFile(file, "utf8")) });
    }
  }
  return out;
}

/** Escapes tags inside learner or source text, exactly like `tag` in backend/.../ai/use-cases.ts. */
export function tag(name: string, value: string): string {
  const safe = value.replaceAll(/<\/?\s*[a-z_]+\s*>/gi, (m) => m.replaceAll("<", "‹").replaceAll(">", "›"));
  return `<${name}>\n${safe}\n</${name}>`;
}

/** The answer schema the backend forces for Prompt Duel answers (PROMPT_DUEL in use-cases.ts). */
export const PROMPT_DUEL_ANSWER_SCHEMA = {
  type: "object",
  properties: { answer: { type: "string", description: "The assistant's answer to the prompt." } },
  required: ["answer"],
  additionalProperties: false,
} as const;

/** Matches `maxTokens` of the live Prompt Duel call, so recorded answers are cut where live ones are. */
export const PROMPT_DUEL_MAX_TOKENS = 300;

const sourceText = (g: PromptDuelGoal) => g.source?.map((s) => s.text).join("\n\n");

/**
 * Recorded runs for a goal use the literal assistant prompt the live call uses (docs/07, Recorded
 * runs step 2), the same user message layout, and the same forced answer schema.
 */
export function promptDuelJobs(g: PromptDuelGoal): RecordJob[] {
  const job = (option: string, prompt: string): RecordJob => {
    const source = sourceText(g);
    return {
      exerciseId: g.id,
      option,
      prompt: {
        system: PROMPT_DUEL_V2.system,
        systemPromptVersion: PROMPT_DUEL_V2.version,
        messages: [{ role: "user", content: [source ? tag("source", source) : null, tag("prompt", prompt)].filter(Boolean).join("\n\n") }],
        jsonSchema: PROMPT_DUEL_ANSWER_SCHEMA,
        answerField: "answer",
        maxTokens: PROMPT_DUEL_MAX_TOKENS,
      },
    };
  };
  return [job("reference", g.referencePrompt), ...g.weakPrompts.map((w, i) => job(`weak-${i}`, w))];
}

export interface LiveRates {
  model: string;
  option: string;
  runs: number;
  /** Outputs that passed every requirement. */
  passed: number;
}

/** Docs/07: the reference passes all checks in 80% or more of its runs; each weak prompt fails at least one in 60% or more. */
export function checkPromptDuelRuns(g: PromptDuelGoal, record: RecordFile | undefined, pinned?: readonly string[]): { result: CheckResult; rates: LiveRates[] } {
  if (!record) return { result: fail("recorded-runs", `no recorded runs for "${g.id}" (run \`pnpm content record --id ${g.id}\`)`), rates: [] };
  const cur = currentRuns(record, pinned);
  const problems: string[] = [];
  if (cur.runs.some((r) => r.source === "fixture")) problems.push("runs come from a fixture file, not a real model");
  const models = pinned ?? [...new Set(cur.runs.map((r) => r.model))];
  if (models.length < MIN_MODELS) problems.push(`needs runs on ${MIN_MODELS} models, has ${models.length}`);
  const options = ["reference", ...g.weakPrompts.map((_, i) => `weak-${i}`)];
  const rates: LiveRates[] = [];
  for (const model of models) {
    for (const option of options) {
      const outputs = cur.runs.filter((r) => r.model === model && r.option === option).flatMap((r) => r.outputs);
      if (outputs.length < MIN_RUNS_PER_MODEL) problems.push(`${model} ${option}: ${outputs.length} runs (needs ${MIN_RUNS_PER_MODEL})`);
      rates.push({ model, option, runs: outputs.length, passed: outputs.filter((o) => passesAll(g.requirements, o.text)).length });
    }
  }
  if (problems.length) return { result: fail("recorded-runs", problems.join("; ")), rates };
  const pct = (x: number) => `${Math.round(x * 100)}%`;
  for (const option of options) {
    const rs = rates.filter((r) => r.option === option);
    const runs = rs.reduce((s, r) => s + r.runs, 0);
    const passRate = rs.reduce((s, r) => s + r.passed, 0) / runs;
    if (option === "reference" && passRate < THRESHOLDS.duelReferencePassRate) {
      problems.push(`the reference prompt passes every requirement in ${pct(passRate)} of runs (needs ${pct(THRESHOLDS.duelReferencePassRate)} or more)`);
    }
    if (option !== "reference" && 1 - passRate < THRESHOLDS.duelWeakFailRate) {
      problems.push(`${option} fails a requirement in ${pct(1 - passRate)} of runs (needs ${pct(THRESHOLDS.duelWeakFailRate)} or more)`);
    }
  }
  return { result: problems.length ? fail("recorded-runs", problems.join("; ")) : pass("recorded-runs"), rates };
}

export interface ExerciseIndexEntry {
  type: string;
  unitId: string;
  hasHallucination?: boolean;
}

/**
 * Fallback types (docs/06-ai-system.md, Fallbacks): a duel falls back to Build the Prompt with the
 * same goal; Teach It Back and Explain fall back to "pick the best explanation", a multiple choice item.
 */
export const FALLBACK_TYPES: Record<LiveKind, string> = {
  promptDuel: "buildThePrompt",
  teachItBack: "multipleChoice",
  explain: "multipleChoice",
};

export interface LiveReport {
  kind: LiveKind;
  id: string;
  file: string;
  passed: boolean;
  results: CheckResult[];
  rates: LiveRates[];
  /** The authored definition (with authoring fields). */
  definition?: AuthoredPromptDuelGoal | AuthoredRubricItem;
}

export interface LiveVerifyDeps {
  exercises: Map<string, ExerciseIndexEntry>;
  records: RecordStore;
  pinnedModels?: readonly string[];
}

function staticChecks(kind: LiveKind, def: AuthoredPromptDuelGoal | AuthoredRubricItem, exercises: Map<string, ExerciseIndexEntry>): CheckResult[] {
  const results: CheckResult[] = [];
  const fb = exercises.get(def.fallbackId);
  if (!fb) results.push(fail("fallback", `fallbackId ${def.fallbackId} is not an exercise in content/exercises`));
  else if (fb.type !== FALLBACK_TYPES[kind]) results.push(fail("fallback", `fallbackId ${def.fallbackId} is ${fb.type}; a ${kind} falls back to ${FALLBACK_TYPES[kind]}`));
  else results.push(pass("fallback"));
  if (kind === "explain") {
    const item = exercises.get(def.id);
    if (!item || item.type !== "spotHallucination") results.push(fail("explain-item", `explain id ${def.id} must be a Spot the Hallucination item`));
    else if (!item.hasHallucination) results.push(fail("explain-item", `${def.id} has no made-up claim to explain`));
    else results.push(pass("explain-item"));
  }
  return results;
}

export async function verifyLive(defs: LiveDefinition[], deps: LiveVerifyDeps): Promise<LiveReport[]> {
  const reports: LiveReport[] = [];
  const seen = new Map<string, number>();
  for (const d of defs) {
    const id = String((d.raw as { id?: unknown })?.id ?? "?");
    seen.set(`${d.kind}:${id}`, (seen.get(`${d.kind}:${id}`) ?? 0) + 1);
  }
  for (const d of defs) {
    const parsed = LIVE_KINDS[d.kind].schema.safeParse(d.raw);
    const id = String((d.raw as { id?: unknown })?.id ?? "?");
    if (!parsed.success) {
      const msg = parsed.error.issues.map((i) => `${i.path.join(".") || "(root)"}: ${i.message}`).join("; ");
      reports.push({ kind: d.kind, id, file: d.file, passed: false, results: [fail("schema", msg)], rates: [] });
      continue;
    }
    const def = parsed.data;
    const results: CheckResult[] = [pass("schema"), ...staticChecks(d.kind, def, deps.exercises)];
    if (path.basename(d.file, ".json") !== def.id) results.push(fail("file-name", `file name must be ${def.id}.json`));
    if ((seen.get(`${d.kind}:${id}`) ?? 0) > 1) results.push(fail("unique-id", `${d.kind} id ${id} is used more than once`));
    let rates: LiveRates[] = [];
    if (d.kind === "promptDuel") {
      const loaded = await deps.records.load(def.id);
      if (loaded && "error" in loaded) results.push(fail("recorded-runs", `bad record file: ${loaded.error}`));
      else {
        const out = checkPromptDuelRuns(def as PromptDuelGoal, loaded, deps.pinnedModels);
        results.push(out.result);
        rates = out.rates;
      }
    }
    reports.push({ kind: d.kind, id: def.id, file: d.file, passed: results.every((r) => r.status !== "fail"), results, rates, definition: def });
  }
  return reports;
}

/** live.json from the passing definitions only, sorted by id so the output is stable. */
export function buildLiveContent(reports: LiveReport[]): LiveContent {
  const pick = <T>(kind: LiveKind) =>
    reports
      .filter((r) => r.kind === kind && r.passed && r.definition)
      .map((r) => published(r.definition!) as T)
      .sort((a, b) => ((a as { id: string }).id < (b as { id: string }).id ? -1 : 1));
  return { formatVersion: 1, promptDuel: pick<PromptDuelGoal>("promptDuel"), teachItBack: pick<RubricItem>("teachItBack"), explain: pick<RubricItem>("explain") };
}

export const serializeLive = (c: LiveContent) => JSON.stringify(c, null, 2) + "\n";
