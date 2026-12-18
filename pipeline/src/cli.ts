// Content pipeline CLI.
//   pnpm content verify --path content/exercises [--write]
//   pnpm content record [--path p | --unit u03 | --id x ... | --live] [--dry-run | --fixtures f.json]
//   pnpm content rerun  --model <retiredModelId> [--dry-run]
import { existsSync, readFileSync } from "node:fs";
import { readFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";
import { LinkChecker } from "./checks/links.ts";
import { ensureSandboxReady, runJavaScript, SandboxUnavailableError } from "./sandbox.ts";
import { fileRecordStore, type RecordStore } from "./records.ts";
import { loadPinnedModels, type PinnedModel } from "./runs/models.ts";
import { jobsFor, type RecordJob } from "./runs/prompts.ts";
import { AuthoredPromptDuelGoalSchema, promptDuelJobs, readLiveDefinitions, type LiveKind, type PromptDuelGoal } from "./live.ts";
import { exerciseIndex } from "./live-bundle.ts";
import { checkLesson, readLessonFile } from "./lessons.ts";
import { fallbackCommand } from "./fallback-command.ts";
import { generateCommand } from "./generate/command.ts";
import { startReviewServer } from "./review/server.ts";
import { moveApproved } from "./review/store.ts";
import { spawnSync } from "node:child_process";
import { publishCommand } from "./publish-command.ts";
import { AnthropicProvider, FixtureProvider, GeminiProvider, type FixtureOutputs, type Provider } from "./runs/providers.ts";
import { estimate, formatUSD, itemsRecordedOn, recordJobs } from "./runs/runner.ts";
import { ExerciseSchema, type Exercise } from "./schemas.ts";
import { findJsonFiles, verifyPath, type ItemReport } from "./verify.ts";

const PIPELINE_DIR = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const REPO_ROOT = path.resolve(PIPELINE_DIR, "..");
const PIPELINE_VERSION = (JSON.parse(readFileSync(path.join(PIPELINE_DIR, "package.json"), "utf8")) as { version: string })
  .version;

const USAGE = `Usage:
  pnpm content verify --path <file-or-dir> [--write]
  pnpm content record [--path <file-or-dir>] [--unit <u03>] [--id <itemId> ...] [--live] [--dry-run | --fixtures <file>]
  pnpm content rerun  --model <retiredModelId> [--dry-run]

verify options:
  --path      Exercise JSON file or directory (searched recursively).
              Relative paths resolve from where you ran the command, then from the repo root.
  --write     Write verification metadata back into each item.

record options (recorded runs on the pinned models, docs/07-content-pipeline.md):
  --path      Where to look for items (default content/exercises).
  --unit      Only items of this unit.
  --id        Only these items or Prompt Duel goals (repeatable).
  --live      Record every Prompt Duel goal in content/live/prompt-duel (reference and weak prompts).
  --runs      Runs per prompt per model (default 5).
  --sync      Always use the sync API, never the Batch API.
  --dry-run   Print what would be sent and the estimated cost. Sends nothing, writes nothing, needs no keys.
  --fixtures  Use canned outputs from a JSON file instead of real models (no network, no keys).
              Fixture runs are stored but marked, and verification rejects them.
Keys: ANTHROPIC_API_KEY and GEMINI_API_KEY from the environment. Models and prices: PINNED_MODELS_JSON.

rerun re-records every item that has runs on --model, using the current pinned models.

  pnpm content fallback [--id <liveId> ... | --all]
Writes static fallback drafts for live definitions (Prompt Duel -> Build the Prompt, Teach It Back
and Explain -> multiple choice) to a review batch in content/drafts, and points each definition's
fallbackId at its draft. --all covers every definition whose fallback is missing.

  pnpm content generate --unit <u06> [--type spot-the-hallucination] [--count 40] [--dry-run | --fixtures <file>]
Drafts items from content/generation/specs/<unit>.json with the strong model (Batch API for 20+),
verifies them, and writes a review batch to content/drafts. Failed items are logged, never published.
Needs ANTHROPIC_API_KEY (model and price: GENERATION_MODEL_JSON).

  pnpm content review [--port 4321]
  pnpm content review --batch <id> --move
Opens the local review tool (127.0.0.1 only): every draft rendered with its verification, approve /
reject / edit with keyboard shortcuts, recorded runs, and label mode. --move moves a batch's approved
items into content/exercises/static. Reviewer name: REVIEWER, else git user.name.

  pnpm content publish [--unit <u03> ...] [--dry-run]
Uploads the bundled packs (pnpm bundle-packs) to Supabase Storage and records them in content_packs,
so apps download them on next launch. Refuses stale packs and items that fail verification.
Needs SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY.`;

/** Relative paths: try the caller's directory first (pnpm sets INIT_CWD), then the repo root. */
function resolveTarget(p: string): string {
  if (path.isAbsolute(p)) return p;
  const fromCaller = path.resolve(process.env.INIT_CWD ?? process.cwd(), p);
  return existsSync(fromCaller) ? fromCaller : path.resolve(REPO_ROOT, p);
}

function printReport(reports: ItemReport[]) {
  for (const r of reports) {
    const where = path.relative(REPO_ROOT, r.file) + (r.index !== undefined ? `[${r.index}]` : "");
    console.log(`${r.passed ? "PASS" : "FAIL"}  ${r.id}  (${r.type})  ${where}`);
    for (const c of r.results) {
      if (c.status === "fail") console.log(`      ✗ ${c.id}: ${c.message}`);
      else if (c.status === "warn") console.log(`      ! ${c.id}: ${c.message}`);
    }
  }
  const failed = reports.filter((r) => !r.passed).length;
  console.log(`\n${reports.length} item(s): ${reports.length - failed} passed, ${failed} failed`);
}

async function hasLessons(target: string): Promise<boolean> {
  for (const f of await findJsonFiles(target)) if (await readLessonFile(f)) return true;
  return false;
}

/** Checks every lesson file under `target`; prints one line per lesson and returns how many failed. */
async function verifyLessonFiles(target: string): Promise<number> {
  const lessons: { file: string; lesson: Record<string, unknown> }[] = [];
  for (const file of await findJsonFiles(target)) {
    const lesson = await readLessonFile(file);
    if (lesson) lessons.push({ file, lesson });
  }
  if (!lessons.length) return 0;
  const contentDir = path.join(REPO_ROOT, "content");
  const index = await exerciseIndex(contentDir);
  const liveIds = new Map<LiveKind, Set<string>>();
  for (const d of await readLiveDefinitions(contentDir)) {
    const id = (d.raw as { id?: unknown })?.id;
    if (typeof id === "string") liveIds.set(d.kind, (liveIds.get(d.kind) ?? new Set()).add(id));
  }
  let failed = 0;
  for (const { file, lesson } of lessons) {
    const results = checkLesson(lesson, index, liveIds);
    const ok = results.every((r) => r.status !== "fail");
    if (!ok) failed++;
    console.log(`${ok ? "PASS" : "FAIL"}  ${String(lesson.id)}  (lesson)  ${path.relative(REPO_ROOT, file)}`);
    for (const r of results) if (r.status === "fail") console.log(`      ✗ ${r.id}: ${r.message}`);
  }
  return failed;
}

async function verify(args: string[]): Promise<number> {
  const { values } = parseArgs({
    args,
    options: { path: { type: "string" }, write: { type: "boolean", default: false } },
    strict: true,
  });
  if (!values.path) {
    console.error(USAGE);
    return 2;
  }
  const target = resolveTarget(values.path);
  if (!existsSync(target)) {
    console.error(`Not found: ${values.path}`);
    return 2;
  }

  // Fail once, clearly, if Docker is down, instead of a sandbox error on every item. Checked on
  // first use, so verifying prompting items or lessons needs no Docker.
  let sandbox: Promise<void> | undefined;

  const links = new LinkChecker({ cachePath: path.join(PIPELINE_DIR, ".cache", "links.json") });
  const reports = await verifyPath(target, {
    run: async (code) => {
      sandbox ??= ensureSandboxReady();
      await sandbox;
      return runJavaScript(code);
    },
    links,
    records: recordsStore(),
    pinnedModels: loadPinnedModels().map((m) => m.id),
    write: values.write,
    pipelineVersion: PIPELINE_VERSION,
  });
  if (reports.length === 0 && !(await hasLessons(target))) {
    console.error(`No exercise or lesson JSON files found in ${values.path}`);
    return 1;
  }
  const lessonFailures = await verifyLessonFiles(target);
  if (reports.length) printReport(reports);
  if (values.write) console.log("Wrote verification metadata.");
  return reports.every((r) => r.passed) && lessonFailures === 0 ? 0 : 1;
}

const recordsStore = () => fileRecordStore(path.join(REPO_ROOT, "content", "records"), REPO_ROOT);

async function loadExercises(target: string): Promise<{ items: Exercise[]; errors: string[] }> {
  const items: Exercise[] = [];
  const errors: string[] = [];
  for (const file of await findJsonFiles(target)) {
    const data: unknown = JSON.parse(await readFile(file, "utf8"));
    for (const raw of Array.isArray(data) ? data : [data]) {
      const t = (raw as { type?: string } | null)?.type;
      if (t !== "pickBetterPrompt" && t !== "buildThePrompt" && t !== "predictAISays") continue;
      const parsed = ExerciseSchema.safeParse(raw);
      if (parsed.success) items.push(parsed.data);
      else errors.push(`${path.relative(REPO_ROOT, file)}: ${(raw as { id?: string }).id ?? "?"} fails the schema; run \`pnpm content verify\` first`);
    }
  }
  return { items, errors };
}

function providersFor(models: readonly PinnedModel[], fixtures?: FixtureOutputs): Record<string, Provider> {
  if (fixtures) {
    const f = new FixtureProvider(fixtures);
    return Object.fromEntries(models.map((m) => [m.provider, f]));
  }
  const keys: Record<string, string | undefined> = { anthropic: process.env.ANTHROPIC_API_KEY, gemini: process.env.GEMINI_API_KEY };
  const missing = [...new Set(models.map((m) => m.provider))].filter((p) => !keys[p]);
  if (missing.length) {
    throw new UsageError(`Missing API key(s): ${missing.map((p) => (p === "anthropic" ? "ANTHROPIC_API_KEY" : "GEMINI_API_KEY")).join(", ")}. Set them in your shell (never commit them), or use --dry-run.`);
  }
  return {
    anthropic: new AnthropicProvider({ apiKey: keys.anthropic ?? "" }),
    gemini: new GeminiProvider({ apiKey: keys.gemini ?? "" }),
  };
}

class UsageError extends Error {}

async function runRecording(jobs: RecordJob[], models: PinnedModel[], store: RecordStore, values: { "dry-run"?: boolean; fixtures?: string; runs?: string; sync?: boolean }): Promise<number> {
  const runsPerModel = values.runs ? Number(values.runs) : undefined;
  if (runsPerModel !== undefined && (!Number.isInteger(runsPerModel) || runsPerModel < 1)) throw new UsageError("--runs must be a whole number of 1 or more");
  const est = estimate(jobs, models, runsPerModel);
  console.log(`${est.items} item(s), ${est.prompts} prompt(s), ${est.requests} request(s) on ${models.map((m) => m.id).join(" and ")}`);
  for (const c of est.costs) console.log(`  ${c.model}: ${c.requests} requests via ${c.batch ? "Batch API" : "sync API"}, estimated ${formatUSD(c.costUSD)}`);
  console.log(`  estimated total ${formatUSD(est.totalCostUSD)}`);
  if (values["dry-run"]) {
    for (const j of jobs) console.log(`  ${j.exerciseId} option ${j.option}: ${JSON.stringify(j.prompt.messages.at(-1)?.content.slice(0, 80))}`);
    console.log("Dry run: nothing sent, nothing written.");
    return 0;
  }
  const fixtures = values.fixtures ? (JSON.parse(await readFile(resolveTarget(values.fixtures), "utf8")) as FixtureOutputs) : undefined;
  const summary = await recordJobs(jobs, {
    models,
    providers: providersFor(models, fixtures),
    store,
    runsPerModel,
    fixture: fixtures !== undefined,
    syncBelow: values.sync ? Number.POSITIVE_INFINITY : undefined,
    log: (l) => console.log(`  ${l}`),
  });
  for (const id of summary.recorded) console.log(`RECORDED  ${id}  ${store.pathFor(id)}`);
  for (const f of summary.failed) {
    console.log(`FAILED    ${f.exerciseId}`);
    for (const e of f.errors.slice(0, 5)) console.log(`      ✗ ${e}`);
  }
  for (const c of summary.costs) console.log(`cost ${c.model}: ${c.requests} runs, ${c.inputTokens} in / ${c.outputTokens} out tokens, ${formatUSD(c.costUSD)}`);
  console.log(`total cost ${formatUSD(summary.totalCostUSD)}`);
  if (summary.recorded.length) console.log("Next: pnpm content verify --path content/exercises --write");
  return summary.failed.length ? 1 : 0;
}

/** Prompt Duel goals from content/live/prompt-duel that pass their schema (verify reports the rest). */
async function loadGoals(): Promise<PromptDuelGoal[]> {
  const defs = await readLiveDefinitions(path.join(REPO_ROOT, "content"));
  return defs.filter((d) => d.kind === "promptDuel").flatMap((d) => {
    const g = AuthoredPromptDuelGoalSchema.safeParse(d.raw);
    if (!g.success) console.error(`${path.relative(REPO_ROOT, d.file)}: fails the schema, skipped`);
    return g.success ? [g.data] : [];
  });
}

async function record(args: string[]): Promise<number> {
  const { values } = parseArgs({
    args,
    options: {
      path: { type: "string" },
      unit: { type: "string" },
      id: { type: "string", multiple: true },
      runs: { type: "string" },
      sync: { type: "boolean", default: false },
      "dry-run": { type: "boolean", default: false },
      fixtures: { type: "string" },
      live: { type: "boolean", default: false },
    },
    strict: true,
  });
  if (values["dry-run"] && values.fixtures) throw new UsageError("use --dry-run or --fixtures, not both");
  const target = resolveTarget(values.path ?? "content/exercises");
  if (!existsSync(target)) throw new UsageError(`Not found: ${values.path}`);
  const { items, errors } = await loadExercises(target);
  for (const e of errors) console.error(e);
  if (errors.length) return 1;
  const goals = await loadGoals();
  const onlyLive = values.live && !values.id?.length && !values.unit && !values.path;
  const chosen = onlyLive ? [] : items.filter((i) => (!values.unit || i.unitId === values.unit) && (!values.id?.length || values.id.includes(i.id)));
  const chosenGoals = goals.filter((g) => (values.live && !values.id?.length) || values.id?.includes(g.id));
  const unknown = (values.id ?? []).filter((id) => !items.some((i) => i.id === id) && !goals.some((g) => g.id === id));
  if (unknown.length) throw new UsageError(`No recorded-runs item or Prompt Duel goal with id ${unknown.join(", ")}`);
  if (chosen.length === 0 && chosenGoals.length === 0) {
    console.log("No Pick the Better Prompt, Build the Prompt, Predict What the AI Will Say items, or Prompt Duel goals matched.");
    return 0;
  }
  return runRecording([...chosen.flatMap(jobsFor), ...chosenGoals.flatMap(promptDuelJobs)], loadPinnedModels(), recordsStore(), values);
}

async function rerun(args: string[]): Promise<number> {
  const { values } = parseArgs({
    args,
    options: { model: { type: "string" }, path: { type: "string" }, runs: { type: "string" }, sync: { type: "boolean", default: false }, "dry-run": { type: "boolean", default: false } },
    strict: true,
  });
  if (!values.model) throw new UsageError("rerun needs --model <modelId>");
  const store = recordsStore();
  const ids = await itemsRecordedOn(store, values.model);
  if (ids.length === 0) {
    console.log(`No records include runs on ${values.model}.`);
    return 0;
  }
  const models = loadPinnedModels();
  if (models.some((m) => m.id === values.model)) {
    console.log(`Note: ${values.model} is still pinned. Replace it in PINNED_MODELS (or PINNED_MODELS_JSON) first if it is being retired.`);
  }
  const { items, errors } = await loadExercises(resolveTarget(values.path ?? "content/exercises"));
  for (const e of errors) console.error(e);
  const found = items.filter((i) => ids.includes(i.id));
  const goals = (await loadGoals()).filter((g) => ids.includes(g.id));
  const gone = ids.filter((id) => !found.some((i) => i.id === id) && !goals.some((g) => g.id === id));
  if (gone.length) console.log(`Skipping records with no matching item: ${gone.join(", ")}`);
  return runRecording([...found.flatMap(jobsFor), ...goals.flatMap(promptDuelJobs)], models, store, values);
}

function reviewerName(): string {
  if (process.env.REVIEWER) return process.env.REVIEWER;
  const git = spawnSync("git", ["config", "user.name"], { encoding: "utf8" });
  return git.status === 0 && git.stdout.trim() ? git.stdout.trim() : "owner";
}

async function review(args: string[]): Promise<number> {
  const { values } = parseArgs({ args, options: { port: { type: "string", default: "4321" }, batch: { type: "string" }, move: { type: "boolean", default: false } }, strict: true });
  let sandbox: Promise<void> | undefined;
  const deps = {
    contentDir: path.join(REPO_ROOT, "content"),
    verify: {
      run: async (code: string) => {
        sandbox ??= ensureSandboxReady();
        await sandbox;
        return runJavaScript(code);
      },
      links: new LinkChecker({ cachePath: path.join(PIPELINE_DIR, ".cache", "links.json") }),
    },
    records: recordsStore(),
    pinnedModels: loadPinnedModels().map((m) => m.id),
    reviewer: reviewerName(),
  };
  if (values.move) {
    if (!values.batch) throw new UsageError("--move needs --batch <id>");
    const out = await moveApproved(values.batch, deps);
    for (const id of out.moved) console.log(`MOVED    ${id} -> content/exercises/static/${id}.json`);
    for (const s of out.skipped) console.log(`SKIPPED  ${s.id}: ${s.reason}`);
    return 0;
  }
  const { url } = await startReviewServer(deps, Number(values.port));
  console.log(`Review tool running at ${url} (reviewer: ${deps.reviewer}). Ctrl+C to stop.`);
  return new Promise<number>(() => {});
}

async function main(argv: string[]): Promise<number> {
  const [command, ...rest] = argv;
  switch (command) {
    case "verify":
      return verify(rest);
    case "record":
      return record(rest);
    case "rerun":
      return rerun(rest);
    case "fallback":
      return fallbackCommand(rest, REPO_ROOT);
    case "generate":
      return generateCommand(rest, REPO_ROOT);
    case "review":
      return review(rest);
    case "publish":
      return publishCommand(rest, { repoRoot: REPO_ROOT, pipelineDir: PIPELINE_DIR, pipelineVersion: PIPELINE_VERSION });
    case undefined:
    case "help":
    case "--help":
      console.log(USAGE);
      return command === undefined ? 2 : 0;
    default:
      console.error(`Unknown command: ${command}\n\n${USAGE}`);
      return 2;
  }
}

try {
  process.exitCode = await main(process.argv.slice(2));
} catch (e) {
  if (e instanceof SandboxUnavailableError || e instanceof UsageError) {
    console.error(e.message);
  } else {
    console.error(e);
  }
  process.exitCode = 1;
}
