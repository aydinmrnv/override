// Which prompts an item needs recorded (docs/07-content-pipeline.md, Recorded runs, step 1):
// every option of a Pick the Better Prompt item, the correct and main distractor prompts of a
// Build the Prompt item, and the prompt of a Predict What the AI Will Say item.
import type { BuildThePromptPayload, Exercise, PickBetterPromptPayload, PredictAISaysPayload } from "../schemas.ts";
import type { RecordOption } from "../records.ts";

export interface ChatMessage {
  role: "user" | "assistant";
  content: string;
}

export interface PromptSpec {
  /** System prompt, when the learner's context implies one (none for plain chat items). */
  system?: string;
  /** Version label of the system prompt, stored with each run ("none" when there is none). */
  systemPromptVersion: string;
  messages: ChatMessage[];
  /** Forces a JSON answer with this schema (structured output), as the live call does. */
  jsonSchema?: Record<string, unknown>;
  /** With `jsonSchema`: the field of the JSON answer that is the output the checks score. */
  answerField?: string;
  /** Overrides the runner's max_tokens, to match the live call's budget. */
  maxTokens?: number;
}

export interface RecordJob {
  exerciseId: string;
  option: RecordOption;
  prompt: PromptSpec;
  /** Build the Prompt: the chips that make up this prompt. */
  chipIds?: string[];
}

const plain = (messages: ChatMessage[]): PromptSpec => ({ systemPromptVersion: "none", messages });

export function pickBetterPromptJobs(id: string, p: PickBetterPromptPayload): RecordJob[] {
  const history: ChatMessage[] = (p.conversation ?? []).map((t) => ({ role: t.role === "ai" ? "assistant" : "user", content: t.text }));
  return p.options.map((option, i) => ({
    exerciseId: id,
    option: i,
    prompt: plain([...history, { role: "user", content: option }]),
  }));
}

/**
 * Chips are phrase fragments ("Write a reminder that the invoice is 2 weeks late", "for a client I
 * want to keep"), so a prompt is its chips in slot order joined by spaces, the way the app shows the
 * assembled prompt.
 */
export const assemblePrompt = (chipTexts: string[]) => chipTexts.map((t) => t.trim()).join(" ");

/** Key: the first accepted chip of every slot. Distractor: the chips no slot accepts (non-"never" first). */
export function buildThePromptChips(p: BuildThePromptPayload): { key: string[]; distractor: string[] } {
  const key = p.slots.map((s) => s.accepted[0]!);
  const accepted = new Set(p.slots.flatMap((s) => s.accepted));
  const others = p.chips.filter((c) => !accepted.has(c.id));
  const soft = others.filter((c) => !c.never);
  return { key, distractor: (soft.length ? soft : others).map((c) => c.id) };
}

export function buildThePromptJobs(id: string, p: BuildThePromptPayload): RecordJob[] {
  const text = new Map(p.chips.map((c) => [c.id, c.text]));
  const { key, distractor } = buildThePromptChips(p);
  const job = (option: "key" | "distractor", chipIds: string[]): RecordJob => ({
    exerciseId: id,
    option,
    chipIds,
    prompt: plain([{ role: "user", content: assemblePrompt(chipIds.map((c) => text.get(c)!)) }]),
  });
  return [job("key", key), job("distractor", distractor)];
}

/** Spans become chat turns: user and source spans are what the person sends, ai spans are earlier AI replies. */
export function predictAISaysJobs(id: string, p: PredictAISaysPayload): RecordJob[] {
  if (p.requiresTools) throw new Error(`${id}: requiresTools items need a tool-enabled run, which the runner does not support yet`);
  const messages: ChatMessage[] = [];
  for (const s of p.spans) {
    const role = s.role === "ai" ? "assistant" : "user";
    const last = messages.at(-1);
    if (last && last.role === role) last.content += (s.break ? "\n\n" : " ") + s.text;
    else messages.push({ role, content: s.text });
  }
  if (messages[0]?.role !== "user") throw new Error(`${id}: the conversation must start with the person, not the AI`);
  return [{ exerciseId: id, option: "prompt", prompt: plain(messages) }];
}

export const RECORDED_TYPES = ["pickBetterPrompt", "buildThePrompt", "predictAISays"] as const;

/** The prompts to record for one item, or [] when its type is not verified by recorded runs. */
export function jobsFor(item: Exercise): RecordJob[] {
  switch (item.type) {
    case "pickBetterPrompt":
      return pickBetterPromptJobs(item.id, item.payload);
    case "buildThePrompt":
      return buildThePromptJobs(item.id, item.payload);
    case "predictAISays":
      return predictAISaysJobs(item.id, item.payload);
    default:
      return [];
  }
}
