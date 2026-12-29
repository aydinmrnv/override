// Shared content schemas. Source of truth for shapes is docs/12-data-models.md;
// keep these in sync with it. JSON Schema copies are exported to /schemas by
// `pnpm schemas` so the iOS app and backend can share them.
import { z } from "zod";

export const BasedOnSchema = z
  .object({
    label: z.string().min(1),
    url: z.url({ protocol: /^https?$/ }),
  })
  .strict();

export const VerificationMethodSchema = z.enum(["recordedRuns", "sourceInExercise", "citedFact", "codeExecution"]);
export type VerificationMethod = z.infer<typeof VerificationMethodSchema>;

/** Per-model, per-option pass counts from recorded runs (docs/12-data-models.md). */
export const RunSummarySchema = z
  .object({
    model: z.string().min(1),
    option: z.union([z.int().nonnegative(), z.string().min(1)]),
    runs: z.int().nonnegative(),
    passed: z.int().nonnegative(),
  })
  .strict();

export const VerificationSchema = z
  .object({
    passed: z.boolean(),
    method: VerificationMethodSchema.optional(),
    checks: z.array(z.string()),
    verifiedAt: z.iso.datetime(),
    pipelineVersion: z.string().min(1),
    runs: z.array(RunSummarySchema).optional(),
    recordsPath: z.string().min(1).optional(),
  })
  .strict();

/** Exercise types from docs/12-data-models.md. Only some have payload schemas (and verifiers) so far. */
export const ExerciseTypeSchema = z.enum([
  "predictOutput",
  "tapTheLine",
  "fillBlank",
  "orderSteps",
  "multipleChoice",
  "pickBetterPrompt",
  "spotTheBug",
  "codeReview",
  "handFix",
  "teachItBack",
  "tapThePart",
  "buildThePrompt",
  "predictAISays",
  "spotHallucination",
  "systemDesign",
  "packContext",
  "driveAgent",
  "runQuery",
]);
export type ExerciseType = z.infer<typeof ExerciseTypeSchema>;

export const LanguageSchema = z.enum(["javascript", "html", "css"]);

const codeLines = z.array(z.string()).min(1);

export const PredictOutputPayloadSchema = z
  .object({
    code: codeLines,
    options: z.array(z.string().min(1)).min(3).max(4),
    answerIndex: z.int().nonnegative(),
  })
  .strict()
  .refine((p) => p.answerIndex < p.options.length, {
    message: "answerIndex must point at one of the options",
    path: ["answerIndex"],
  });
export type PredictOutputPayload = z.infer<typeof PredictOutputPayloadSchema>;

export const TapTheLinePayloadSchema = z
  .object({
    prompt: z.string().min(1),
    code: codeLines,
    answerLines: z.array(z.int().nonnegative()).min(1),
  })
  .strict()
  .refine((p) => p.answerLines.every((i) => i < p.code.length), {
    message: "every answerLines index must point at a line of code",
    path: ["answerLines"],
  })
  .refine((p) => new Set(p.answerLines).size === p.answerLines.length, {
    message: "answerLines must not repeat",
    path: ["answerLines"],
  });
export type TapTheLinePayload = z.infer<typeof TapTheLinePayloadSchema>;

// ---------------------------------------------------------------------------
// Prompting types (pivot, docs/12-data-models.md "Prompting payloads (pivot)")
// ---------------------------------------------------------------------------

const unique = <T>(xs: readonly T[]) => new Set(xs).size === xs.length;
const text = z.string().min(1);

export const SpanSchema = z
  .object({
    id: text,
    text: text,
    role: z.enum(["user", "ai", "source"]),
    break: z.boolean().optional(),
  })
  .strict();
export type Span = z.infer<typeof SpanSchema>;
const spans = z.array(SpanSchema).min(1).refine((xs) => unique(xs.map((s) => s.id)), "span ids must be unique");

const num = z.number().int().nonnegative();
/** Deterministic checks run on AI output (Prompt Duel requirements and recorded runs). */
export const FixedCheckSchema = z.discriminatedUnion("kind", [
  z.object({ id: text, label: text, kind: z.literal("bulletCount"), equals: num.optional(), min: num.optional(), max: num.optional() }).strict(),
  z.object({ id: text, label: text, kind: z.literal("wordCount"), min: num.optional(), max: num.optional() }).strict(),
  z.object({ id: text, label: text, kind: z.literal("lineCount"), min: num.optional(), max: num.optional() }).strict(),
  z.object({ id: text, label: text, kind: z.literal("includesAll"), values: z.array(text).min(1) }).strict(),
  z.object({ id: text, label: text, kind: z.literal("includesAny"), values: z.array(text).min(1) }).strict(),
  z.object({ id: text, label: text, kind: z.literal("excludesAll"), values: z.array(text).min(1) }).strict(),
  z.object({ id: text, label: text, kind: z.literal("matchesPattern"), pattern: text }).strict(),
  z.object({ id: text, label: text, kind: z.literal("validJSON"), requiredKeys: z.array(text).optional() }).strict(),
  z.object({ id: text, label: text, kind: z.literal("endsWithQuestion") }).strict(),
]);
export type FixedCheck = z.infer<typeof FixedCheckSchema>;
const checks = z.array(FixedCheckSchema).min(1).refine((xs) => unique(xs.map((c) => c.id)), "check ids must be unique");

export const MultipleChoicePayloadSchema = z
  .object({ prompt: text, options: z.array(text).min(2).max(4), answerIndex: z.int().nonnegative() })
  .strict()
  .refine((p) => p.answerIndex < p.options.length, { message: "answerIndex must point at one of the options", path: ["answerIndex"] })
  .refine((p) => unique(p.options), { message: "options must be distinct", path: ["options"] });
export type MultipleChoicePayload = z.infer<typeof MultipleChoicePayloadSchema>;

/** `{{n}}` placeholders in a Fill the Blank text or code. */
export function blankPlaceholders(source: string): number[] {
  return [...source.matchAll(/\{\{(\d+)\}\}/g)].map((m) => Number(m[1]));
}

/**
 * `fillBlank` payload (docs/12-data-models.md). Blanks are `{{n}}` placeholders in `text` (a
 * prompt) or `code` (AI for Coding), exactly one of the two. Each placeholder 0..n-1 appears once,
 * every accepted token is in the word bank, and the bank has at least one distractor.
 */
export const FillBlankPayloadSchema = z
  .object({
    prompt: text.optional(),
    text: text.optional(),
    code: codeLines.optional(),
    blanks: z.array(z.object({ accepted: z.array(text).min(1) }).strict()).min(1).max(4),
    wordBank: z.array(text).min(2).max(8),
  })
  .strict()
  .refine((p) => (p.text === undefined) !== (p.code === undefined), { message: "set exactly one of text or code", path: ["text"] })
  .refine(
    (p) => {
      const found = blankPlaceholders(p.text ?? (p.code ?? []).join("\n")).sort((a, b) => a - b);
      return found.length === p.blanks.length && found.every((n, i) => n === i);
    },
    { message: "placeholders must be {{0}} to {{n-1}}, each once, one per blank", path: ["blanks"] },
  )
  .refine((p) => p.blanks.every((b) => b.accepted.every((t) => p.wordBank.includes(t))), { message: "every accepted token must be in the word bank", path: ["wordBank"] })
  .refine((p) => p.wordBank.some((t) => !p.blanks.some((b) => b.accepted.includes(t))), { message: "the word bank needs at least one distractor", path: ["wordBank"] })
  .refine((p) => unique(p.wordBank), { message: "word bank tokens must be distinct", path: ["wordBank"] });
export type FillBlankPayload = z.infer<typeof FillBlankPayloadSchema>;

const isPermutation = (order: number[], n: number) => order.length === n && unique(order) && order.every((i) => i >= 0 && i < n);
/**
 * `orderSteps` payload. `items` are shown in the stored order, so the stored order must not
 * already be a right answer; `correctOrder` and each of `acceptedOrders` list item indices.
 */
export const OrderStepsPayloadSchema = z
  .object({
    prompt: text,
    items: z.array(text).min(3).max(6),
    correctOrder: z.array(z.int().nonnegative()),
    acceptedOrders: z.array(z.array(z.int().nonnegative())).min(1).optional(),
  })
  .strict()
  .refine((p) => unique(p.items), { message: "steps must be distinct", path: ["items"] })
  .refine((p) => [p.correctOrder, ...(p.acceptedOrders ?? [])].every((o) => isPermutation(o, p.items.length)), {
    message: "correctOrder and acceptedOrders must each use every step index once",
    path: ["correctOrder"],
  })
  .refine((p) => [p.correctOrder, ...(p.acceptedOrders ?? [])].every((o) => !o.every((v, i) => v === i)), {
    message: "the stored order of items must not already be a right answer (shuffle them)",
    path: ["items"],
  });
export type OrderStepsPayload = z.infer<typeof OrderStepsPayloadSchema>;

export const TapThePartPayloadSchema = z
  .object({ prompt: text, spans, answerSpanIds: z.array(text).min(1), allowsMultiple: z.boolean() })
  .strict()
  .refine((p) => p.answerSpanIds.every((id) => p.spans.some((s) => s.id === id)), { message: "every answerSpanIds id must be a span", path: ["answerSpanIds"] })
  .refine((p) => unique(p.answerSpanIds), { message: "answerSpanIds must not repeat", path: ["answerSpanIds"] })
  .refine((p) => p.allowsMultiple || p.answerSpanIds.length === 1, { message: "single-select items need exactly one answer span", path: ["answerSpanIds"] })
  .refine((p) => p.answerSpanIds.length < p.spans.length, { message: "at least one span must be wrong", path: ["answerSpanIds"] });
export type TapThePartPayload = z.infer<typeof TapThePartPayloadSchema>;

const turn = z.object({ role: z.enum(["user", "ai"]), text }).strict();
export const PickBetterPromptPayloadSchema = z
  .object({
    mode: z.enum(["single", "followUp"]).optional(),
    conversation: z.array(turn).min(2).optional(),
    goal: text,
    options: z.array(text).min(2).max(3),
    answerIndex: z.int().nonnegative(),
    whyBetter: text,
    checks: checks.optional(),
    recordedOutputs: z.array(z.object({ option: z.int().nonnegative(), text }).strict()).optional(),
  })
  .strict()
  .refine((p) => p.answerIndex < p.options.length, { message: "answerIndex must point at one of the options", path: ["answerIndex"] })
  .refine((p) => unique(p.options), { message: "options must be distinct", path: ["options"] })
  .refine((p) => (p.mode === "followUp") === (p.conversation !== undefined), { message: "followUp mode needs a conversation, and only followUp mode has one", path: ["conversation"] })
  .refine((p) => (p.recordedOutputs ?? []).every((o) => o.option < p.options.length), { message: "recordedOutputs must point at options", path: ["recordedOutputs"] });
export type PickBetterPromptPayload = z.infer<typeof PickBetterPromptPayloadSchema>;

export const BuildThePromptPayloadSchema = z
  .object({
    goal: text,
    slots: z.array(z.object({ id: text, label: text, required: z.boolean(), accepted: z.array(text).min(1) }).strict()).min(2).max(5),
    chips: z.array(z.object({ id: text, text: text, never: z.boolean().optional() }).strict()).min(3).max(10),
    checks,
    recordedOutputs: z.array(z.object({ chipIds: z.array(text).min(1), text }).strict()).optional(),
  })
  .strict()
  .refine((p) => unique(p.slots.map((s) => s.id)), { message: "slot ids must be unique", path: ["slots"] })
  .refine((p) => unique(p.chips.map((c) => c.id)), { message: "chip ids must be unique", path: ["chips"] })
  .refine((p) => p.slots.every((s) => s.accepted.every((id) => p.chips.some((c) => c.id === id && !c.never))), {
    message: "accepted chips must exist and must not be never chips",
    path: ["slots"],
  })
  .refine((p) => p.slots.some((s) => s.required), { message: "at least one slot must be required", path: ["slots"] })
  .refine((p) => p.chips.some((c) => !p.slots.some((s) => s.accepted.includes(c.id))), { message: "needs at least one distractor chip", path: ["chips"] });
export type BuildThePromptPayload = z.infer<typeof BuildThePromptPayloadSchema>;

export const PredictAISaysPayloadSchema = z
  .object({
    spans,
    question: text,
    options: z.array(text).min(3).max(4),
    answerIndex: z.int().nonnegative(),
    recordedOutput: z.object({ model: text, text }).strict(),
    explanation: text.optional(),
    requiresTools: z.boolean().optional(),
  })
  .strict()
  .refine((p) => p.answerIndex < p.options.length, { message: "answerIndex must point at one of the options", path: ["answerIndex"] })
  .refine((p) => unique(p.options), { message: "options must be distinct", path: ["options"] });
export type PredictAISaysPayload = z.infer<typeof PredictAISaysPayloadSchema>;

export const HallucinationTypeSchema = z.enum([
  "invented-fact",
  "invented-source",
  "wrong-number",
  "wrong-date",
  "unsupported-by-source",
  "quote-distorted",
  "outdated",
  "overgeneralized",
  "math-error",
  "agreeable-error",
]);

const answerSpan = SpanSchema.extend({ supportedBy: z.array(text) }).strict();
export const SpotHallucinationPayloadSchema = z
  .object({
    task: text,
    source: spans,
    answer: z.array(answerSpan).min(2),
    hasHallucination: z.boolean(),
    hallucinationSpanIds: z.array(text),
    hallucinationType: HallucinationTypeSchema.optional(),
    diagnosisOptions: z.array(text).min(2).max(4).optional(),
    diagnosisAnswerIndex: z.int().nonnegative().optional(),
    fixOptions: z.array(text).min(2).max(4).optional(),
    fixAnswerIndex: z.int().nonnegative().optional(),
    ai: z.object({ claim: text, caughtLine: text.optional() }).strict().optional(),
  })
  .strict()
  .refine((p) => unique(p.answer.map((a) => a.id)), { message: "answer span ids must be unique", path: ["answer"] })
  .refine((p) => (p.diagnosisOptions === undefined) === (p.diagnosisAnswerIndex === undefined), { message: "diagnosisOptions and diagnosisAnswerIndex go together", path: ["diagnosisAnswerIndex"] })
  .refine((p) => p.diagnosisAnswerIndex === undefined || p.diagnosisAnswerIndex < (p.diagnosisOptions?.length ?? 0), { message: "diagnosisAnswerIndex must point at an option", path: ["diagnosisAnswerIndex"] })
  .refine((p) => (p.fixOptions === undefined) === (p.fixAnswerIndex === undefined), { message: "fixOptions and fixAnswerIndex go together", path: ["fixAnswerIndex"] })
  .refine((p) => p.fixAnswerIndex === undefined || p.fixAnswerIndex < (p.fixOptions?.length ?? 0), { message: "fixAnswerIndex must point at an option", path: ["fixAnswerIndex"] })
  .refine((p) => !p.hasHallucination || p.hallucinationType !== undefined, { message: "items with a hallucination need hallucinationType", path: ["hallucinationType"] })
  .refine((p) => p.hasHallucination || (p.diagnosisOptions === undefined && p.fixOptions === undefined), { message: "Diagnose and Fix steps need a made-up claim to follow", path: ["hasHallucination"] })
  .refine((p) => p.diagnosisOptions === undefined || unique(p.diagnosisOptions), { message: "diagnosisOptions must be distinct", path: ["diagnosisOptions"] })
  .refine((p) => p.fixOptions === undefined || unique(p.fixOptions), { message: "fixOptions must be distinct", path: ["fixOptions"] });
export type SpotHallucinationPayload = z.infer<typeof SpotHallucinationPayloadSchema>;

/** The common envelope every exercise item shares. `payload` is validated per type. */
export const ExerciseEnvelopeSchema = z
  .object({
    id: z.string().min(1),
    type: ExerciseTypeSchema,
    unitId: z.string().min(1),
    concepts: z.array(z.string().min(1)).min(1),
    difficulty: z.int().min(1),
    /** Omitted for text-only (prompting) items. */
    language: LanguageSchema.optional(),
    basedOn: z.array(BasedOnSchema),
    explanation: z.string().min(1),
    altExplanation: z.string().min(1).optional(),
    verification: VerificationSchema.optional(),
    reviewedBy: z.string().min(1).optional(),
    reviewedAt: z.iso.datetime().optional(),
    payload: z.record(z.string(), z.unknown()),
  })
  .strict();
export type ExerciseEnvelope = z.infer<typeof ExerciseEnvelopeSchema>;

// ---------------------------------------------------------------------------
// Hands-on types (software engineering refocus, docs/05-exercise-types.md)
// ---------------------------------------------------------------------------

/** What a box in a system diagram is. The app picks the icon from this. */
export const NodeKindSchema = z.enum([
  "client", "dns", "cdn", "loadBalancer", "gateway", "server", "worker", "cache", "database", "replica", "queue", "storage", "service", "agent", "tool", "file", "folder", "user", "commit", "key", "item",
]);
const ids = z.array(text);

const diagramNode = z
  .object({
    id: text,
    kind: NodeKindSchema.optional(),
    label: text.max(24),
    /** Small second line, such as "98% CPU". */
    detail: text.max(40).optional(),
    /** Makes the node an empty slot (build mode): component ids that are right here. */
    accepted: ids.min(1).optional(),
    /** What happens in the simulated run when a wrong component sits here. */
    ifWrong: text.max(140).optional(),
    /** Sharper notes for particular wrong components. */
    ifWrongBy: z.array(z.object({ component: text, note: text.max(140) }).strict()).optional(),
  })
  .strict();

/**
 * `systemDesign` payload: one architecture diagram, three ways to play it.
 * - `build`: put components into the empty slots, then watch a request run through.
 * - `trace`: tap the boxes in the order a request visits them.
 * - `find`: tap the box that answers the question (the bottleneck, the single point of failure).
 */
export const SystemDesignPayloadSchema = z
  .object({
    mode: z.enum(["build", "trace", "find"]),
    prompt: text.max(180),
    /** Requirements or numbers the design must meet. */
    facts: z.array(text.max(70)).max(4).optional(),
    nodes: z.array(diagramNode).min(3).max(9),
    /** Top to bottom, left to right. Every node sits in exactly one row. */
    rows: z.array(ids.min(1).max(3)).min(2).max(6),
    links: z.array(z.object({ from: text, to: text, dashed: z.boolean().optional() }).strict()).min(2),
    components: z.array(z.object({ id: text, kind: NodeKindSchema, label: text.max(24) }).strict()).min(3).max(6).optional(),
    /** The request, stop by stop. The run in `build`, the answer in `trace`. */
    path: z.array(z.object({ node: text, note: text.max(90) }).strict()).min(2).max(8).optional(),
    answerNodeIds: ids.min(1).optional(),
  })
  .strict()
  .superRefine((p, ctx) => {
    const issue = (message: string, ...path: (string | number)[]) => ctx.addIssue({ code: "custom", message, path });
    const nodeIds = new Set(p.nodes.map((n) => n.id));
    if (nodeIds.size !== p.nodes.length) issue("node ids must be unique", "nodes");
    const placed = p.rows.flat();
    if (!unique(placed) || placed.length !== nodeIds.size || placed.some((id) => !nodeIds.has(id))) issue("rows must place every node exactly once", "rows");
    if (p.links.some((l) => l.from === l.to || !nodeIds.has(l.from) || !nodeIds.has(l.to))) issue("links must join two different nodes", "links");
    for (const n of p.nodes) if (!p.links.some((l) => l.from === n.id || l.to === n.id)) issue(`node "${n.id}" has no link`, "links");
    const linked = (a: string, b: string) => p.links.some((l) => (l.from === a && l.to === b) || (l.from === b && l.to === a));
    if (p.path) {
      if (p.path.some((s) => !nodeIds.has(s.node))) issue("path must visit nodes in the diagram", "path");
      else p.path.forEach((s, i) => i > 0 && !linked(p.path![i - 1]!.node, s.node) && issue(`no link between "${p.path![i - 1]!.node}" and "${s.node}"`, "path", i));
    }
    const slots = p.nodes.filter((n) => n.accepted);
    if (p.mode !== "build") {
      if (slots.length || p.components) issue("only build mode has slots and components", "nodes");
      if (p.nodes.some((n) => !n.kind)) issue("every node needs a kind", "nodes");
    }
    if (p.mode === "build") {
      if (!slots.length || !p.components || !p.path) return issue("build mode needs slots, components, and a path", "mode");
      const componentIds = new Set(p.components.map((c) => c.id));
      if (componentIds.size !== p.components.length) issue("component ids must be unique", "components");
      if (p.components.length <= slots.length) issue("needs at least one component that is left over", "components");
      if (p.nodes.some((n) => !n.accepted && !n.kind)) issue("every node that is not a slot needs a kind", "nodes");
      for (const s of slots) {
        if (!s.ifWrong) issue(`slot "${s.id}" needs ifWrong`, "nodes");
        if (s.accepted!.some((id) => !componentIds.has(id))) issue(`slot "${s.id}" accepts an unknown component`, "nodes");
        if ((s.ifWrongBy ?? []).some((w) => !componentIds.has(w.component) || s.accepted!.includes(w.component))) issue(`slot "${s.id}" ifWrongBy must name wrong components`, "nodes");
        if (!p.path.some((x) => x.node === s.id)) issue(`the run never reaches slot "${s.id}"`, "path");
      }
      if (!assignable(slots.map((s) => s.accepted!))) issue("no way to fill every slot, each component is used once", "components");
    }
    if (p.mode === "trace" && !p.path) issue("trace mode needs a path", "path");
    if (p.mode === "find") {
      if (!p.answerNodeIds) issue("find mode needs answerNodeIds", "answerNodeIds");
      else if (!unique(p.answerNodeIds) || p.answerNodeIds.some((id) => !nodeIds.has(id)) || p.answerNodeIds.length >= nodeIds.size) issue("answerNodeIds must be some of the nodes", "answerNodeIds");
    } else if (p.answerNodeIds) issue("only find mode has answerNodeIds", "answerNodeIds");
  });
export type SystemDesignPayload = z.infer<typeof SystemDesignPayloadSchema>;

/** Whether each slot can get its own accepted component. */
function assignable(slots: string[][], used: ReadonlySet<string> = new Set()): boolean {
  const [first, ...rest] = slots;
  if (!first) return true;
  return first.some((id) => !used.has(id) && assignable(rest, new Set([...used, id])));
}

/**
 * `packContext` payload: choose what goes into the AI's context (or stays in a memory file)
 * within a budget. `must` items are needed, `cut` items hurt, `ok` items are fine either way.
 */
export const PackContextPayloadSchema = z
  .object({
    prompt: text.max(180),
    /** What the budget counts, shown on the meter. */
    unit: z.enum(["tokens", "lines"]),
    budget: z.int().positive(),
    /** Memory files start full and get trimmed. Context starts empty. */
    startsFull: z.boolean().optional(),
    items: z
      .array(z.object({ id: text, title: text.max(80), detail: text.max(90).optional(), cost: z.int().positive(), keep: z.enum(["must", "ok", "cut"]), why: text.max(120) }).strict())
      .min(4)
      .max(8),
  })
  .strict()
  .refine((p) => unique(p.items.map((i) => i.id)), { message: "item ids must be unique", path: ["items"] })
  .refine((p) => p.items.some((i) => i.keep === "must") && p.items.some((i) => i.keep === "cut"), { message: "needs at least one must and one cut item", path: ["items"] })
  .refine((p) => p.items.filter((i) => i.keep === "must").reduce((n, i) => n + i.cost, 0) <= p.budget, { message: "the must items don't fit the budget", path: ["budget"] })
  .refine((p) => p.items.reduce((n, i) => n + i.cost, 0) > p.budget, { message: "everything fits, so there is nothing to choose", path: ["budget"] });
export type PackContextPayload = z.infer<typeof PackContextPayloadSchema>;

/**
 * `driveAgent` payload: a scripted coding session. The agent acts, the learner decides what to
 * say or do next. Right means the best move at every step on the first try.
 */
export const DriveAgentPayloadSchema = z
  .object({
    task: text.max(180),
    steps: z
      .array(
        z
          .object({
            agent: z.array(z.object({ kind: z.enum(["says", "runs", "edits", "output"]), text: text.max(260) }).strict()).min(1).max(4),
            question: text.max(90).optional(),
            choices: z.array(z.object({ text: text.max(200), reply: text.max(200) }).strict()).min(2).max(3),
            answerIndex: z.int().nonnegative(),
          })
          .strict()
          .refine((s) => s.answerIndex < s.choices.length, { message: "answerIndex must point at one of the choices", path: ["answerIndex"] })
          .refine((s) => unique(s.choices.map((c) => c.text)), { message: "choices must be distinct", path: ["choices"] }),
      )
      .min(1)
      .max(4),
  })
  .strict();
export type DriveAgentPayload = z.infer<typeof DriveAgentPayloadSchema>;

/** A small table of data. Matches `DataTable` in the app. */
export const DataTableSchema = z
  .object({
    name: z.string().min(1).optional(),
    columns: z.array(z.string().min(1)).min(1).max(5),
    rows: z.array(z.array(z.string())).max(8),
  })
  .strict()
  .refine((t) => t.rows.every((r) => r.length === t.columns.length), { message: "every row needs one cell per column", path: ["rows"] });
export type DataTable = z.infer<typeof DataTableSchema>;

/**
 * `runQuery` payload: tables, a query with parts to choose, and what each combination returns.
 * `checks/runQuery.ts` runs all of them on a real database.
 */
export const RunQueryPayloadSchema = z
  .object({
    prompt: text.max(160),
    tables: z.array(DataTableSchema).min(1).max(3),
    query: z.array(z.string().min(1).max(60)).min(1).max(8),
    slots: z.array(z.object({ options: z.array(text.max(48)).min(2).max(4) }).strict()).min(1).max(3),
    answer: z.array(z.int().nonnegative()),
    results: z.array(
      z
        .object({ picks: z.array(z.int().nonnegative()), columns: z.array(z.string()).min(1).max(5).optional(), rows: z.array(z.array(z.string())).max(8).optional(), error: text.optional() })
        .strict()
        .refine((r) => (r.error === undefined) === (r.columns !== undefined && r.rows !== undefined), { message: "a result has rows or an error" }),
    ),
  })
  .strict()
  .refine((p) => p.tables.every((t) => t.name) && unique(p.tables.map((t) => t.name!)), { message: "tables need distinct names", path: ["tables"] })
  .refine((p) => p.slots.every((s) => unique(s.options)), { message: "options must be distinct", path: ["slots"] })
  .refine((p) => p.answer.length === p.slots.length && p.answer.every((a, i) => a < p.slots[i]!.options.length), {
    message: "answer needs one option index per slot",
    path: ["answer"],
  })
  .refine(
    (p) => {
      const used = p.query.map((line) => [...line.matchAll(/\{\{(\d+)\}\}/g)].map((m) => Number(m[1])));
      return used.every((l) => l.length <= 1) && JSON.stringify(used.flat()) === JSON.stringify(p.slots.map((_, i) => i));
    },
    { message: "each slot appears once, in order, one per line", path: ["query"] },
  )
  .refine((p) => p.results.length === p.slots.reduce((n, s) => n * s.options.length, 1), { message: "one result per combination", path: ["results"] });
export type RunQueryPayload = z.infer<typeof RunQueryPayloadSchema>;

/** Payload schemas for the types the pipeline can verify today. */
export const PAYLOAD_SCHEMAS = {
  predictOutput: PredictOutputPayloadSchema,
  tapTheLine: TapTheLinePayloadSchema,
  multipleChoice: MultipleChoicePayloadSchema,
  fillBlank: FillBlankPayloadSchema,
  orderSteps: OrderStepsPayloadSchema,
  tapThePart: TapThePartPayloadSchema,
  pickBetterPrompt: PickBetterPromptPayloadSchema,
  buildThePrompt: BuildThePromptPayloadSchema,
  predictAISays: PredictAISaysPayloadSchema,
  spotHallucination: SpotHallucinationPayloadSchema,
  systemDesign: SystemDesignPayloadSchema,
  packContext: PackContextPayloadSchema,
  driveAgent: DriveAgentPayloadSchema,
  runQuery: RunQueryPayloadSchema,
} as const satisfies Partial<Record<ExerciseType, z.ZodType>>;

export type VerifiableType = keyof typeof PAYLOAD_SCHEMAS;

export function isVerifiableType(t: string): t is VerifiableType {
  return Object.hasOwn(PAYLOAD_SCHEMAS, t);
}

/** A full exercise item (envelope + typed payload) for the verifiable types. */
export const ExerciseSchema = z.discriminatedUnion("type", [
  ExerciseEnvelopeSchema.extend({
    type: z.literal("predictOutput"),
    payload: PredictOutputPayloadSchema,
  }),
  ExerciseEnvelopeSchema.extend({
    type: z.literal("tapTheLine"),
    payload: TapTheLinePayloadSchema,
  }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("multipleChoice"), payload: MultipleChoicePayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("fillBlank"), payload: FillBlankPayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("orderSteps"), payload: OrderStepsPayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("tapThePart"), payload: TapThePartPayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("pickBetterPrompt"), payload: PickBetterPromptPayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("buildThePrompt"), payload: BuildThePromptPayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("predictAISays"), payload: PredictAISaysPayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("spotHallucination"), payload: SpotHallucinationPayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("systemDesign"), payload: SystemDesignPayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("packContext"), payload: PackContextPayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("driveAgent"), payload: DriveAgentPayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("runQuery"), payload: RunQueryPayloadSchema }),
]);
export type Exercise = z.infer<typeof ExerciseSchema>;

/** Code examples on a teach card are tiny (docs/05-exercise-types.md). Matches `TeachCard.maxCodeLines` in the app. */
export const TEACH_CARD_MAX_CODE_LINES = 6;

const nonBlank = z.string().refine((s) => s.trim().length > 0, { message: "must not be blank" });

/** Boxes joined by arrows. Matches `TeachDiagram` in the app. */
export const TeachDiagramSchema = z
  .object({
    nodes: z.array(z.object({ id: text, kind: NodeKindSchema, label: text.max(24), detail: text.max(40).optional() }).strict()).min(2).max(9),
    rows: z.array(ids.min(1).max(3)).min(1).max(6),
    links: z.array(z.object({ from: text, to: text, dashed: z.boolean().optional() }).strict()).min(1),
    active: ids.min(1).optional(),
  })
  .strict()
  .superRefine((d, ctx) => {
    const issue = (message: string, path: string) => ctx.addIssue({ code: "custom", message, path: [path] });
    const nodeIds = new Set(d.nodes.map((n) => n.id));
    if (nodeIds.size !== d.nodes.length) issue("node ids must be unique", "nodes");
    const placed = d.rows.flat();
    if (!unique(placed) || placed.length !== nodeIds.size || placed.some((id) => !nodeIds.has(id))) issue("rows must place every node exactly once", "rows");
    if (d.links.some((l) => l.from === l.to || !nodeIds.has(l.from) || !nodeIds.has(l.to))) issue("links must join two different nodes", "links");
    if ((d.active ?? []).some((id) => !nodeIds.has(id))) issue("active must name nodes in the diagram", "active");
  });

/** Who says what to whom, top to bottom. Matches `TeachSequence` in the app. */
export const TeachSequenceSchema = z
  .object({
    actors: z.array(text.max(16)).min(2).max(3),
    messages: z.array(z.object({ from: z.int().nonnegative(), to: z.int().nonnegative(), text: text.max(40), dashed: z.boolean().optional(), lost: z.boolean().optional() }).strict()).min(1).max(6),
    active: z.int().nonnegative().optional(),
  })
  .strict()
  .refine((s) => s.messages.every((m) => m.from !== m.to && m.from < s.actors.length && m.to < s.actors.length), {
    message: "a message goes from one actor to another",
    path: ["messages"],
  })
  .refine((s) => s.active === undefined || s.active < s.messages.length, { message: "active must point at a message", path: ["active"] });

/** Numbers as a picture, with where they come from. Matches `TeachChart` in the app. */
export const TeachChartSchema = z
  .object({
    kind: z.enum(["bar", "line", "parts"]),
    title: text.max(60),
    unit: text.max(12).optional(),
    labels: z.array(text.max(28)).min(2).max(8),
    /** What the labels of a line chart count, such as "Items". */
    xLabel: text.max(24).optional(),
    series: z.array(z.object({ name: text.max(24).optional(), values: z.array(z.number().nonnegative()) }).strict()).min(1).max(2),
    /** `source`: published numbers. `calculated`: worked out from a rule. `example`: made up to show the idea. */
    basis: z.enum(["source", "calculated", "example"]),
    source: BasedOnSchema.optional(),
    /** How a calculated chart was worked out. */
    note: text.max(120).optional(),
  })
  .strict()
  .superRefine((c, ctx) => {
    const issue = (message: string, path: string) => ctx.addIssue({ code: "custom", message, path: [path] });
    if (!unique(c.labels)) issue("labels must be distinct", "labels");
    if (c.series.some((s) => s.values.length !== c.labels.length)) issue("every series needs one value per label", "series");
    if (!c.series.some((s) => s.values.some((v) => v > 0))) issue("a chart needs a value above 0", "series");
    if (c.kind !== "line") {
      if (c.series.length > 1) issue("only a line chart has two series", "series");
      if (c.labels.length > 6) issue("bars and parts have at most 6 labels", "labels");
    }
    if ((c.kind === "line") !== (c.xLabel !== undefined)) issue("a line chart needs xLabel, other charts have none", "xLabel");
    if (c.series.length === 2 && (c.series.some((s) => !s.name) || c.series[0]!.name === c.series[1]!.name)) issue("two series need distinct names", "series");
    if ((c.basis === "source") !== (c.source !== undefined)) issue("source goes with basis \"source\", and is needed there", "source");
    if ((c.basis === "calculated") !== (c.note !== undefined)) issue("note goes with basis \"calculated\", and is needed there", "note");
  });

/** The real things a story is about, and what moves between them. Matches `TeachScene` in the app. */
export const TeachSceneSchema = z
  .object({
    parts: z
      .array(
        z
          .object({
            id: text,
            kind: NodeKindSchema,
            label: text.max(24),
            /** Makes the part a browser window, with this in its address bar. */
            address: text.max(24).optional(),
            /** One thing that belongs to the part, in code type: an IP address, a stored cookie. */
            detail: text.max(32).optional(),
            text: text.max(60).optional(),
            items: z.array(z.object({ label: text.max(20), value: text.max(20).optional() }).strict()).min(1).max(4).optional(),
            marked: z.int().nonnegative().optional(),
            button: text.max(20).optional(),
          })
          .strict()
          .refine((p) => p.marked === undefined || p.marked < (p.items?.length ?? 0), { message: "marked must point at an item", path: ["marked"] })
          .refine((p) => p.button === undefined || p.address !== undefined, { message: "only a browser window has a button", path: ["button"] }),
      )
      .min(2)
      .max(4),
    rows: z.array(ids.min(1).max(2)).min(1).max(4),
    messages: z.array(z.object({ from: text, to: text, text: text.max(60).optional(), code: z.boolean().optional(), held: z.boolean().optional() }).strict()).min(1).max(4).optional(),
    active: ids.min(1).optional(),
  })
  .strict()
  .superRefine((s, ctx) => {
    const issue = (message: string, path: string) => ctx.addIssue({ code: "custom", message, path: [path] });
    const partIds = new Set(s.parts.map((p) => p.id));
    if (partIds.size !== s.parts.length) issue("part ids must be unique", "parts");
    const placed = s.rows.flat();
    if (!unique(placed) || placed.length !== partIds.size || placed.some((id) => !partIds.has(id))) issue("rows must place every part exactly once", "rows");
    if ((s.active ?? []).some((id) => !partIds.has(id))) issue("active must name parts of the scene", "active");
    const place = (id: string) => {
      const row = s.rows.findIndex((r) => r.includes(id));
      return row < 0 ? undefined : { row, column: s.rows[row]!.indexOf(id), alone: s.rows[row]!.length === 1 };
    };
    for (const m of s.messages ?? []) {
      const from = place(m.from);
      const to = place(m.to);
      const across = from && to && from.row === to.row && from.column !== to.column;
      const down = from && to && Math.abs(from.row - to.row) === 1 && (from.alone || to.alone || from.column === to.column);
      if (!across && !down) issue("a message goes between two parts next to each other", "messages");
      if (across && m.text !== undefined) issue("a message between parts side by side has no text", "messages");
      if (down && m.text === undefined) issue("a message between rows needs text", "messages");
    }
  });

/** Places on a world map. The app works out the distance itself. Matches `TeachMap` in the app. */
export const TeachMapSchema = z
  .object({
    places: z.array(z.object({ name: text.max(20), latitude: z.number().min(-57).max(78), longitude: z.number().min(-180).max(180) }).strict()).min(1).max(10),
    trip: z.object({ from: z.int().nonnegative(), to: z.int().nonnegative() }).strict().optional(),
    active: z.int().nonnegative().optional(),
  })
  .strict()
  .refine((m) => !m.trip || (m.trip.from !== m.trip.to && m.trip.from < m.places.length && m.trip.to < m.places.length), { message: "a trip goes from one place to another", path: ["trip"] })
  .refine((m) => m.active === undefined || m.active < m.places.length, { message: "active must point at a place", path: ["active"] });

/** One tap of a teach card's worked example. Matches `TeachStep` in the app. */
/** A page title is a few words, at most two lines on a small iPhone. */
export const TEACH_TITLE_MAX_LENGTH = 40;

export const TeachStepSchema = z
  .object({
    /** Sums up `text`, above it. Without one the card's title stays. */
    title: nonBlank.max(TEACH_TITLE_MAX_LENGTH).optional(),
    text: nonBlank,
    code: z.array(z.string()).min(1).max(8).optional(),
    table: DataTableSchema.optional(),
    flow: z.object({ items: z.array(nonBlank).min(2).max(6), active: z.int().nonnegative().optional(), loop: z.boolean().optional() }).strict().optional(),
    note: z.object({ label: nonBlank, text: nonBlank }).strict().optional(),
    diagram: TeachDiagramSchema.optional(),
    sequence: TeachSequenceSchema.optional(),
    chart: TeachChartSchema.optional(),
    scene: TeachSceneSchema.optional(),
    map: TeachMapSchema.optional(),
    highlight: z.array(z.int().nonnegative()).optional(),
  })
  .strict()
  .refine((s) => [s.code, s.table, s.flow, s.note, s.diagram, s.sequence, s.chart, s.scene, s.map].filter((v) => v !== undefined).length <= 1, { message: "a step shows one picture at most" })
  .refine((s) => s.flow?.active === undefined || s.flow.active < s.flow.items.length, {
    message: "active must point at a flow item",
    path: ["flow"],
  })
  .refine((s) => (s.highlight ?? []).every((i) => i < (s.code?.length ?? s.table?.rows.length ?? (s.chart?.kind === "line" ? s.chart.series.length : s.chart?.labels.length) ?? 0)), {
    message: "highlight must point at a code line, a table row, or a bar, part, or line of a chart",
    path: ["highlight"],
  });

/** `teachCard` payload (docs/12-data-models.md). `highlightLine` is zero-based (docs/19-screens.md, S14). */
export const TeachCardPayloadSchema = z
  .object({
    title: nonBlank,
    body: nonBlank,
    code: z.array(z.string()).max(TEACH_CARD_MAX_CODE_LINES).optional(),
    glossaryTerm: z.string().optional(),
    highlightLine: z.int().nonnegative().optional(),
    steps: z.array(TeachStepSchema).min(1).max(5).optional(),
  })
  .strict()
  .refine((p) => p.highlightLine === undefined || p.highlightLine < (p.code?.length ?? 0), {
    message: "highlightLine must point at a line of code",
    path: ["highlightLine"],
  })
  .refine((p) => new Set((p.steps ?? []).map((s) => s.title !== undefined)).size <= 1, {
    message: "give every step a title, or none",
    path: ["steps"],
  });
export type TeachCardPayload = z.infer<typeof TeachCardPayloadSchema>;

/**
 * A teach card, stored like an exercise (`type: "teachCard"`, prefix `tc`) in content/exercises and a
 * pack's `exercises` array. It uses the common envelope without the graded fields (`explanation`,
 * `difficulty`), and `language` is optional (plain text when missing). See docs/00-decisions.md.
 */
export const TeachCardSchema = z
  .object({
    id: z.string().min(1),
    type: z.literal("teachCard"),
    unitId: z.string().min(1),
    concepts: z.array(z.string().min(1)).min(1),
    language: LanguageSchema.optional(),
    basedOn: z.array(BasedOnSchema),
    verification: VerificationSchema.optional(),
    reviewedBy: z.string().min(1).optional(),
    reviewedAt: z.iso.datetime().optional(),
    payload: TeachCardPayloadSchema,
  })
  .strict();
export type TeachCard = z.infer<typeof TeachCardSchema>;
