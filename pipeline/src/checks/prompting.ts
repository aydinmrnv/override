// Verification for the prompting exercise types (docs/05-exercise-types.md).
// Three methods: source in exercise, recorded runs, cited fact.
import type { RecordFile, RecordStore } from "../records.ts";
import { currentRuns, MIN_MODELS, MIN_RUNS_PER_MODEL, THRESHOLDS } from "../records.ts";
import type {
  BuildThePromptPayload,
  FixedCheck,
  PickBetterPromptPayload,
  PredictAISaysPayload,
  SpotHallucinationPayload,
  VerificationMethod,
} from "../schemas.ts";
import { passesAll } from "./fixedChecks.ts";
import { fail, pass, type CheckResult } from "./types.ts";

export function verificationMethodFor(type: string): VerificationMethod {
  switch (type) {
    case "predictOutput":
    case "tapTheLine":
      return "codeExecution";
    case "spotHallucination":
      return "sourceInExercise";
    case "pickBetterPrompt":
    case "buildThePrompt":
    case "predictAISays":
      return "recordedRuns";
    default:
      return "citedFact";
  }
}

/** Cited-fact items must cite at least one source. Links themselves are checked by the link checker. */
export function checkCitedFact(basedOn: unknown[]): CheckResult {
  return basedOn.length > 0 ? pass("cited-source") : fail("cited-source", "cited-fact items need at least one basedOn source");
}

/** Source in exercise: exactly the unsupported claims are marked as hallucinations. */
export function checkSpotHallucination(p: SpotHallucinationPayload): CheckResult[] {
  const sourceIds = new Set(p.source.map((s) => s.id));
  const problems: string[] = [];
  if (p.source.some((s) => s.role !== "source")) problems.push('every source span needs role "source"');
  if (p.answer.some((a) => a.role !== "ai")) problems.push('every answer span needs role "ai"');
  for (const a of p.answer) {
    for (const ref of a.supportedBy) if (!sourceIds.has(ref)) problems.push(`answer span "${a.id}" cites missing source span "${ref}"`);
  }
  const unsupported = p.answer.filter((a) => a.supportedBy.length === 0).map((a) => a.id).sort();
  const marked = [...p.hallucinationSpanIds].sort();
  if (unsupported.join() !== marked.join()) {
    problems.push(`hallucinationSpanIds [${marked.join(", ")}] must equal the unsupported answer spans [${unsupported.join(", ")}]`);
  }
  if (p.hasHallucination !== marked.length > 0) problems.push("hasHallucination must match whether any span is marked");
  if (p.answer.every((a) => a.supportedBy.length === 0)) problems.push("at least one answer span must be supported, or the item teaches nothing");
  return [problems.length ? fail("source-tags", problems.join("; ")) : pass("source-tags")];
}

/**
 * Fix step: which follow-up repairs the answer is a claim about how models behave, so the key
 * must rest on a cited source (provider guidance such as "ask for a supporting quote for each
 * claim"). Recorded runs can replace this once the runner covers follow-ups
 * (docs/decisions/open/2026-12-17-sth-fix-keys.md). Diagnose keys follow from the source tags
 * and the taxonomy, so the source-tags check and review cover them.
 */
export function checkSpotHallucinationFix(p: SpotHallucinationPayload, basedOn: unknown[]): CheckResult[] {
  if (p.fixOptions === undefined) return [];
  return basedOn.length > 0
    ? [pass("fix-key")]
    : [fail("fix-key", "Fix steps claim how models respond to a follow-up; cite the guidance in basedOn")];
}

interface Rate {
  model: string;
  option: number | string;
  runs: number;
  passed: number;
}

const rate = (r: Rate) => (r.runs === 0 ? 0 : r.passed / r.runs);
const pct = (x: number) => `${Math.round(x * 100)}%`;

function evidenceProblems(record: RecordFile, options: (number | string)[]): string[] {
  const problems: string[] = [];
  const models = [...new Set(record.runs.map((r) => r.model))];
  if (models.length < MIN_MODELS) problems.push(`needs runs on ${MIN_MODELS} models, has ${models.length}`);
  for (const m of models) {
    for (const o of options) {
      const n = record.runs.filter((r) => r.model === m && r.option === o).reduce((sum, r) => sum + r.outputs.length, 0);
      if (n < MIN_RUNS_PER_MODEL) problems.push(`${m} option ${o}: ${n} runs (needs ${MIN_RUNS_PER_MODEL})`);
    }
  }
  return problems;
}

/** Pass counts per model and option, scored with the item's fixed checks. */
export function scoreRuns(record: RecordFile, checks: FixedCheck[]): Rate[] {
  const out = new Map<string, Rate>();
  for (const r of record.runs) {
    const key = `${r.model}\u0000${r.option}`;
    const entry = out.get(key) ?? { model: r.model, option: r.option, runs: 0, passed: 0 };
    for (const o of r.outputs) {
      entry.runs++;
      if (passesAll(checks, o.text)) entry.passed++;
    }
    out.set(key, entry);
  }
  return [...out.values()];
}

/** Label counts per model for Predict What the AI Will Say: `passed` counts outputs labelled with that option. */
export function labelRuns(record: RecordFile, optionCount: number): Rate[] {
  const out: Rate[] = [];
  const models = [...new Set(record.runs.map((r) => r.model))];
  for (const model of models) {
    const outputs = record.runs.filter((r) => r.model === model).flatMap((r) => r.outputs);
    for (let o = 0; o < optionCount; o++) {
      out.push({ model, option: o, runs: outputs.length, passed: outputs.filter((x) => x.label === o).length });
    }
  }
  return out;
}

function thresholdResult(rates: Rate[], isKey: (o: number | string) => boolean, keyMin: number, otherMax: number): CheckResult {
  const problems: string[] = [];
  for (const r of rates) {
    const x = rate(r);
    if (isKey(r.option) && x < keyMin) problems.push(`${r.model} key option ${r.option} at ${pct(x)} (needs ${pct(keyMin)} or more)`);
    if (!isKey(r.option) && x > otherMax) problems.push(`${r.model} option ${r.option} at ${pct(x)} (needs ${pct(otherMax)} or less)`);
  }
  return problems.length ? fail("recorded-runs", problems.join("; ")) : pass("recorded-runs");
}

async function loadRecord(store: RecordStore, id: string, pinned?: readonly string[]): Promise<RecordFile | CheckResult> {
  const record = await store.load(id);
  if (record === undefined) return fail("recorded-runs", `no recorded runs for "${id}" (run \`pnpm content record\` first)`);
  if ("error" in record) return fail("recorded-runs", `bad record file: ${record.error}`);
  const current = currentRuns(record, pinned);
  if (pinned) {
    const missing = pinned.filter((m) => !current.runs.some((r) => r.model === m));
    if (missing.length) return fail("recorded-runs", `no runs on pinned model(s) ${missing.join(", ")} (run \`pnpm content record --id ${id}\`)`);
  }
  if (current.runs.some((r) => r.source === "fixture")) {
    return fail("recorded-runs", "runs come from a fixture file, not a real model; record them for real before publishing");
  }
  return current;
}

export interface RecordedRunsResult {
  results: CheckResult[];
  rates: Rate[];
}

const isResult = (x: RecordFile | CheckResult): x is CheckResult => "status" in x;

export async function checkPickBetterPrompt(id: string, p: PickBetterPromptPayload, store: RecordStore, pinned?: readonly string[]): Promise<RecordedRunsResult> {
  if (!p.checks) return { results: [fail("recorded-runs", "pickBetterPrompt needs fixed checks to score recorded runs")], rates: [] };
  const record = await loadRecord(store, id, pinned);
  if (isResult(record)) return { results: [record], rates: [] };
  const options = p.options.map((_, i) => i);
  const evidence = evidenceProblems(record, options);
  if (evidence.length) return { results: [fail("recorded-runs", evidence.join("; "))], rates: [] };
  const rates = scoreRuns(record, p.checks);
  const results = [thresholdResult(rates, (o) => o === p.answerIndex, THRESHOLDS.keyPassRate, THRESHOLDS.otherPassRate)];
  const shown = (p.recordedOutputs ?? []).filter((o) => !record.runs.some((r) => r.option === o.option && r.outputs.some((x) => x.text === o.text)));
  if (shown.length) results.push(fail("recorded-outputs", `recordedOutputs for options [${shown.map((o) => o.option).join(", ")}] are not in the recorded runs word for word`));
  return { results, rates };
}

export async function checkBuildThePrompt(id: string, p: BuildThePromptPayload, store: RecordStore, pinned?: readonly string[]): Promise<RecordedRunsResult> {
  const record = await loadRecord(store, id, pinned);
  if (isResult(record)) return { results: [record], rates: [] };
  const evidence = evidenceProblems(record, ["key", "distractor"]);
  if (evidence.length) return { results: [fail("recorded-runs", evidence.join("; "))], rates: [] };
  const rates = scoreRuns(record, p.checks);
  return { results: [thresholdResult(rates, (o) => o === "key", THRESHOLDS.keyPassRate, THRESHOLDS.otherPassRate)], rates };
}

export async function checkPredictAISays(id: string, p: PredictAISaysPayload, store: RecordStore, pinned?: readonly string[]): Promise<RecordedRunsResult> {
  const record = await loadRecord(store, id, pinned);
  if (isResult(record)) return { results: [record], rates: [] };
  const problems: string[] = [];
  const models = [...new Set(record.runs.map((r) => r.model))];
  if (models.length < MIN_MODELS) problems.push(`needs runs on ${MIN_MODELS} models, has ${models.length}`);
  for (const m of models) {
    const outputs = record.runs.filter((r) => r.model === m).flatMap((r) => r.outputs);
    if (outputs.length < MIN_RUNS_PER_MODEL) problems.push(`${m}: ${outputs.length} runs (needs ${MIN_RUNS_PER_MODEL})`);
    if (outputs.some((o) => o.label === undefined)) problems.push(`${m}: every output needs a reviewer label (an option index or null)`);
    if (outputs.some((o) => typeof o.label === "number" && o.label >= p.options.length)) problems.push(`${m}: a label points past the options`);
  }
  if (!record.runs.some((r) => r.model === p.recordedOutput.model && r.outputs.some((o) => o.text === p.recordedOutput.text))) {
    problems.push("recordedOutput must be one of the recorded outputs, word for word");
  }
  if (problems.length) return { results: [fail("recorded-runs", problems.join("; "))], rates: [] };
  const rates = labelRuns(record, p.options.length);
  return {
    results: [thresholdResult(rates, (o) => o === p.answerIndex, THRESHOLDS.predictKeyRate, THRESHOLDS.predictDistractorRate)],
    rates,
  };
}
