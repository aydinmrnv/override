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
  "sortIt",
  "tapThePart",
  "buildThePrompt",
  "predictAISays",
  "spotHallucination",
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

export const SortItPayloadSchema = z
  .object({
    prompt: text,
    groups: z.array(z.object({ id: text, label: text }).strict()).min(2).max(4),
    items: z.array(z.object({ id: text, text: text, group: text }).strict()).min(4).max(8),
  })
  .strict()
  .refine((p) => unique(p.groups.map((g) => g.id)), { message: "group ids must be unique", path: ["groups"] })
  .refine((p) => unique(p.items.map((i) => i.id)), { message: "item ids must be unique", path: ["items"] })
  .refine((p) => p.items.every((i) => p.groups.some((g) => g.id === i.group)), { message: "every item group must be one of the groups", path: ["items"] })
  .refine((p) => p.groups.every((g) => p.items.some((i) => i.group === g.id)), { message: "every group needs at least one item", path: ["groups"] });
export type SortItPayload = z.infer<typeof SortItPayloadSchema>;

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

/** Payload schemas for the types the pipeline can verify today. */
export const PAYLOAD_SCHEMAS = {
  predictOutput: PredictOutputPayloadSchema,
  tapTheLine: TapTheLinePayloadSchema,
  multipleChoice: MultipleChoicePayloadSchema,
  fillBlank: FillBlankPayloadSchema,
  orderSteps: OrderStepsPayloadSchema,
  sortIt: SortItPayloadSchema,
  tapThePart: TapThePartPayloadSchema,
  pickBetterPrompt: PickBetterPromptPayloadSchema,
  buildThePrompt: BuildThePromptPayloadSchema,
  predictAISays: PredictAISaysPayloadSchema,
  spotHallucination: SpotHallucinationPayloadSchema,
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
  ExerciseEnvelopeSchema.extend({ type: z.literal("sortIt"), payload: SortItPayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("tapThePart"), payload: TapThePartPayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("pickBetterPrompt"), payload: PickBetterPromptPayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("buildThePrompt"), payload: BuildThePromptPayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("predictAISays"), payload: PredictAISaysPayloadSchema }),
  ExerciseEnvelopeSchema.extend({ type: z.literal("spotHallucination"), payload: SpotHallucinationPayloadSchema }),
]);
export type Exercise = z.infer<typeof ExerciseSchema>;

/** Code examples on a teach card are tiny (docs/05-exercise-types.md). Matches `TeachCard.maxCodeLines` in the app. */
export const TEACH_CARD_MAX_CODE_LINES = 6;

const nonBlank = z.string().refine((s) => s.trim().length > 0, { message: "must not be blank" });

/** `teachCard` payload (docs/12-data-models.md). `highlightLine` is zero-based (docs/19-screens.md, S14). */
export const TeachCardPayloadSchema = z
  .object({
    title: nonBlank,
    body: nonBlank,
    code: z.array(z.string()).max(TEACH_CARD_MAX_CODE_LINES).optional(),
    glossaryTerm: z.string().optional(),
    highlightLine: z.int().nonnegative().optional(),
  })
  .strict()
  .refine((p) => p.highlightLine === undefined || p.highlightLine < (p.code?.length ?? 0), {
    message: "highlightLine must point at a line of code",
    path: ["highlightLine"],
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
