// Fallback generators (issue #75, docs/06-ai-system.md "Fallbacks"). Every live step ships with a
// static fallback the app plays offline, out of Sparks, or at the daily cap:
//   - Prompt Duel   -> Build the Prompt with the same goal, showing the duel's recorded outputs.
//   - Teach It Back -> "pick the best explanation": multiple choice from the stored reference
//   - Explain          explanation (the key) and the stored misconceptions (the distractors).
// Generators are deterministic: they rearrange authored, reviewed text and recorded outputs, and
// never ask a model. Drafts go to a review batch (content/drafts), not straight into packs.
import { passesAll } from "./checks/fixedChecks.ts";
import { sha256 } from "./pack.ts";
import type { AuthoredPromptDuelGoal, AuthoredRubricItem } from "./live.ts";
import { currentRuns, type RecordFile } from "./records.ts";

type JSONObject = Record<string, unknown>;

/** Stable, id-seeded position for the key, so regenerating gives the same item. */
export function keyPosition(seed: string, optionCount: number): number {
  return parseInt(sha256(seed).slice(0, 8), 16) % optionCount;
}

/** Teach It Back or Explain -> multiple choice. Needs 2 or 3 misconceptions (3 or 4 options, docs/06). */
export function multipleChoiceFallback(def: AuthoredRubricItem, opts: { id: string; unitId: string; concepts: string[]; basedOn: unknown[] }): JSONObject {
  // Same shape as the key (capital letter, final period), so style never gives the answer away.
  const sentence = (t: string) => {
    const x = t.trim();
    return x.charAt(0).toUpperCase() + x.slice(1) + (/[.!?]$/.test(x) ? "" : ".");
  };
  const distractors = def.misconceptions.slice(0, 3).map(sentence);
  if (distractors.length < 2) throw new Error(`${def.id}: a pick-the-best-explanation fallback needs at least 2 misconceptions (has ${distractors.length})`);
  const answerIndex = keyPosition(opts.id, distractors.length + 1);
  const options = [...distractors];
  options.splice(answerIndex, 0, def.referenceExplanation);
  const prompt = def.context ? `${def.question}\n\n${def.context}` : def.question;
  return {
    id: opts.id,
    type: "multipleChoice",
    unitId: opts.unitId,
    concepts: opts.concepts,
    difficulty: 1,
    basedOn: opts.basedOn,
    explanation: def.referenceExplanation,
    payload: { prompt, options, answerIndex },
  };
}

/** Splits a prompt into chip-sized parts: sentences, then clauses after commas. */
export function splitPrompt(prompt: string): string[] {
  const sentences = prompt.match(/[^.!?]+[.!?]*/g)?.map((s) => s.trim()).filter(Boolean) ?? [prompt];
  return sentences.flatMap((s) => s.split(/,\s+/).map((p) => p.trim())).filter(Boolean);
}

/**
 * Prompt Duel -> Build the Prompt. Key chips are the goal's easy-mode `chips` when it has them, else
 * the reference prompt split into parts; each weak prompt becomes a distractor chip. A goal with a
 * source gets a required first chip that pastes it, because the AI only sees what the prompt holds.
 * Slots are generic ("Part 1"...) for the reviewer to rename. Shown outputs come from the duel's own
 * recorded runs on the first pinned model: a passing reference output for the key chips, and a
 * failing output for each weak chip.
 */
export function buildThePromptFallback(
  goal: AuthoredPromptDuelGoal,
  opts: { id: string; unitId: string; concepts: string[]; basedOn: unknown[]; record?: RecordFile; pinned?: readonly string[] },
): JSONObject {
  let parts = goal.chips?.length ? goal.chips : splitPrompt(goal.referencePrompt);
  // Build the Prompt has at most 5 slots; keep one free for the source.
  const maxParts = goal.source?.length ? 4 : 5;
  if (parts.length > maxParts) parts = [...parts.slice(0, maxParts - 1), parts.slice(maxParts - 1).join(", ")];
  const keyChips = parts.map((text, i) => ({ id: `c${i + 1}`, text }));
  const source = goal.source?.map((s) => s.text).join("\n\n");
  if (source) keyChips.unshift({ id: "c0", text: `Here is the text: ${source}` });
  const weakChips = goal.weakPrompts.slice(0, 10 - keyChips.length).map((text, i) => ({ id: `w${i + 1}`, text }));
  if (weakChips.length === 0) throw new Error(`${goal.id}: a Build the Prompt fallback needs at least one weak prompt as a distractor chip`);
  const slots = keyChips.map((c, i) => ({ id: `s${i + 1}`, label: c.id === "c0" ? "Context" : `Part ${i + (source ? 0 : 1)}`, required: true, accepted: [c.id] }));

  const recordedOutputs: { chipIds: string[]; text: string }[] = [];
  if (opts.record) {
    const cur = currentRuns(opts.record, opts.pinned);
    const model = opts.pinned?.[0] ?? cur.runs[0]?.model;
    const outputs = (option: string) => cur.runs.filter((r) => r.model === model && r.option === option).flatMap((r) => r.outputs.map((o) => o.text));
    const good = outputs("reference").find((t) => passesAll(goal.requirements, t));
    if (good) recordedOutputs.push({ chipIds: keyChips.map((c) => c.id), text: good });
    weakChips.forEach((_, i) => {
      const bad = outputs(`weak-${i}`).find((t) => !passesAll(goal.requirements, t));
      if (bad) recordedOutputs.push({ chipIds: [`w${i + 1}`], text: bad });
    });
  }
  return {
    id: opts.id,
    type: "buildThePrompt",
    unitId: opts.unitId,
    concepts: opts.concepts,
    difficulty: 1,
    basedOn: opts.basedOn,
    explanation: "A prompt that gives the AI every part of the goal gets an answer that meets each requirement.",
    payload: {
      goal: goal.goal,
      slots,
      chips: [...keyChips, ...weakChips],
      checks: goal.requirements,
      ...(recordedOutputs.length ? { recordedOutputs } : {}),
    },
  };
}
