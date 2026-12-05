// Shared content schemas. Source of truth for shapes is docs/12-data-models.md;
// keep these in sync with it. JSON Schema copies are exported to /schemas by
// `pnpm schemas` so the iOS app and backend can share them.
import { z } from "zod";
import { displayLength } from "./checks/text.ts";

export const BasedOnSchema = z
  .object({
    label: z.string().min(1),
    url: z.url({ protocol: /^https?$/ }),
  })
  .strict();

export const VerificationSchema = z
  .object({
    passed: z.boolean(),
    checks: z.array(z.string()),
    verifiedAt: z.iso.datetime(),
    pipelineVersion: z.string().min(1),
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
  "sortIt",
  "pickTheFile",
  "spotTheBug",
  "codeReview",
  "handFix",
  "teachItBack",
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

const nonBlankText = z.string().refine((s) => s.trim().length > 0, { message: "must not be blank" });

/** Duplicate entries in `values`, compared after trimming. */
function duplicates(values: string[]): string[] {
  const seen = new Set<string>();
  const dupes = new Set<string>();
  for (const v of values.map((x) => x.trim())) (seen.has(v) ? dupes : seen).add(v);
  return [...dupes];
}

/** Sort It limits (docs/05-exercise-types.md, docs/12-data-models.md). */
export const SORT_IT_MIN_GROUPS = 2;
export const SORT_IT_MAX_GROUPS = 4;
export const SORT_IT_MIN_ITEMS = 4;
export const SORT_IT_MAX_ITEMS = 8;
export const SORT_IT_MAX_ITEM_CHARS = 40;

export const SortItPayloadSchema = z
  .object({
    prompt: nonBlankText,
    groups: z.array(nonBlankText).min(SORT_IT_MIN_GROUPS).max(SORT_IT_MAX_GROUPS),
    items: z
      .array(
        z
          .object({
            text: nonBlankText.refine((s) => displayLength(s) <= SORT_IT_MAX_ITEM_CHARS, {
              message: `must be at most ${SORT_IT_MAX_ITEM_CHARS} characters`,
            }),
            group: z.int().nonnegative(),
          })
          .strict(),
      )
      .min(SORT_IT_MIN_ITEMS)
      .max(SORT_IT_MAX_ITEMS),
  })
  .strict()
  .superRefine((p, ctx) => {
    for (const label of duplicates(p.groups)) {
      ctx.addIssue({ code: "custom", message: `group label "${label}" is used more than once`, path: ["groups"] });
    }
    for (const text of duplicates(p.items.map((i) => i.text))) {
      ctx.addIssue({ code: "custom", message: `item text "${text}" is used more than once`, path: ["items"] });
    }
    p.items.forEach((item, i) => {
      if (item.group >= p.groups.length) {
        ctx.addIssue({
          code: "custom",
          message: `group ${item.group} does not exist (there are ${p.groups.length} groups)`,
          path: ["items", i, "group"],
        });
      }
    });
    p.groups.forEach((label, g) => {
      if (!p.items.some((item) => item.group === g)) {
        ctx.addIssue({ code: "custom", message: `group "${label}" has no items`, path: ["groups", g] });
      }
    });
  });
export type SortItPayload = z.infer<typeof SortItPayloadSchema>;

/** Pick the File limits (docs/05-exercise-types.md, docs/12-data-models.md). */
export const PICK_THE_FILE_MAX_FILES = 15;
export const PICK_THE_FILE_MAX_FOLDER_DEPTH = 4;
export const PICK_THE_FILE_MAX_SEGMENT_CHARS = 32;
export const PICK_THE_FILE_MIN_ANSWERS = 1;
export const PICK_THE_FILE_MAX_ANSWERS = 3;
export const PICK_THE_FILE_MIN_WRONG_FILES = 2;

/** Problems with one relative file path, or an empty list when it is fine. */
export function filePathProblems(file: string): string[] {
  const problems: string[] = [];
  if (file.startsWith("/")) problems.push("must be relative (no leading /)");
  const segments = file.split("/");
  const inner = file.startsWith("/") ? segments.slice(1) : segments;
  if (inner.some((s) => s.length === 0)) problems.push("must not have empty segments");
  if (inner.some((s) => s === ".." || s === ".")) problems.push('must not use "." or ".." segments');
  if (inner.some((s) => s.trim() !== s)) problems.push("segments must not start or end with spaces");
  const long = inner.filter((s) => displayLength(s) > PICK_THE_FILE_MAX_SEGMENT_CHARS);
  for (const s of long) problems.push(`segment "${s}" is ${displayLength(s)} chars (max ${PICK_THE_FILE_MAX_SEGMENT_CHARS})`);
  const folders = inner.length - 1;
  if (folders > PICK_THE_FILE_MAX_FOLDER_DEPTH) {
    problems.push(`is ${folders} folders deep (max ${PICK_THE_FILE_MAX_FOLDER_DEPTH})`);
  }
  return problems;
}

export const PickTheFilePayloadSchema = z
  .object({
    goal: nonBlankText,
    rootName: nonBlankText
      .refine(
        (s) =>
          !s.includes("/") &&
          s !== "." &&
          s !== ".." &&
          s.trim() === s &&
          displayLength(s) <= PICK_THE_FILE_MAX_SEGMENT_CHARS,
        {
          message: `must be one folder name (no "/", not "." or "..", no outer spaces) of at most ${PICK_THE_FILE_MAX_SEGMENT_CHARS} chars`,
        },
      )
      .optional(),
    files: z.array(z.string().min(1)).min(PICK_THE_FILE_MIN_ANSWERS + PICK_THE_FILE_MIN_WRONG_FILES).max(PICK_THE_FILE_MAX_FILES),
    answerFiles: z.array(z.int().nonnegative()).min(PICK_THE_FILE_MIN_ANSWERS).max(PICK_THE_FILE_MAX_ANSWERS),
  })
  .strict()
  .superRefine((p, ctx) => {
    p.files.forEach((file, i) => {
      for (const problem of filePathProblems(file)) {
        ctx.addIssue({ code: "custom", message: `"${file}" ${problem}`, path: ["files", i] });
      }
    });
    for (const file of duplicates(p.files)) {
      ctx.addIssue({ code: "custom", message: `file "${file}" is listed more than once`, path: ["files"] });
    }
    // A path can't be both a file and a folder of another file, or the tree can't be drawn.
    const fileSet = new Set(p.files);
    for (const file of p.files) {
      const parts = file.split("/");
      for (let n = 1; n < parts.length; n++) {
        const folder = parts.slice(0, n).join("/");
        if (fileSet.has(folder)) {
          ctx.addIssue({ code: "custom", message: `"${folder}" is a file but "${file}" uses it as a folder`, path: ["files"] });
        }
      }
    }
    p.answerFiles.forEach((index, i) => {
      if (index >= p.files.length) {
        ctx.addIssue({
          code: "custom",
          message: `answer file ${index} does not exist (there are ${p.files.length} files)`,
          path: ["answerFiles", i],
        });
      }
    });
    const answers = new Set(p.answerFiles);
    if (answers.size !== p.answerFiles.length) {
      ctx.addIssue({ code: "custom", message: "answerFiles must not repeat", path: ["answerFiles"] });
    }
    const wrong = p.files.length - answers.size;
    if (wrong < PICK_THE_FILE_MIN_WRONG_FILES) {
      ctx.addIssue({
        code: "custom",
        message: `at least ${PICK_THE_FILE_MIN_WRONG_FILES} files must not be answers (found ${wrong})`,
        path: ["answerFiles"],
      });
    }
  });
export type PickTheFilePayload = z.infer<typeof PickTheFilePayloadSchema>;

/**
 * The common envelope every exercise item shares. `payload` is validated per type.
 * `language` is optional here because types with no code (`sortIt`, `pickTheFile`) omit it; the
 * full `ExerciseSchema` requires it for every type that shows code.
 */
export const ExerciseEnvelopeSchema = z
  .object({
    id: z.string().min(1),
    type: ExerciseTypeSchema,
    unitId: z.string().min(1),
    concepts: z.array(z.string().min(1)).min(1),
    difficulty: z.int().min(1),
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
  sortIt: SortItPayloadSchema,
  pickTheFile: PickTheFilePayloadSchema,
} as const satisfies Partial<Record<ExerciseType, z.ZodType>>;

export type VerifiableType = keyof typeof PAYLOAD_SCHEMAS;

export function isVerifiableType(t: string): t is VerifiableType {
  return Object.hasOwn(PAYLOAD_SCHEMAS, t);
}

/** Envelope for types that show code: `language` is required. */
const CodeEnvelopeSchema = ExerciseEnvelopeSchema.extend({ language: LanguageSchema });
/** Envelope for types with no code: `language` is not allowed (strict mode rejects it). */
const PlainEnvelopeSchema = ExerciseEnvelopeSchema.omit({ language: true });

/** A full exercise item (envelope + typed payload) for the verifiable types. */
export const ExerciseSchema = z.discriminatedUnion("type", [
  CodeEnvelopeSchema.extend({
    type: z.literal("predictOutput"),
    payload: PredictOutputPayloadSchema,
  }),
  CodeEnvelopeSchema.extend({
    type: z.literal("tapTheLine"),
    payload: TapTheLinePayloadSchema,
  }),
  PlainEnvelopeSchema.extend({
    type: z.literal("sortIt"),
    payload: SortItPayloadSchema,
  }),
  PlainEnvelopeSchema.extend({
    type: z.literal("pickTheFile"),
    payload: PickTheFilePayloadSchema,
  }),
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

/** Learner profiles (docs/12-data-models.md, "Setup answers and learner profile"). */
export const LearnerProfileSchema = z.enum(["starter", "builder", "shipper"]);
export type LearnerProfile = z.infer<typeof LearnerProfileSchema>;

const noRepeats = (values: readonly unknown[]) => new Set(values).size === values.length;

/**
 * A unit (docs/12-data-models.md, Unit) with the unit graph fields `prerequisites` and `skippableBy`
 * (docs/04-curriculum.md, "Launch unit graph"). Both graph fields are required in authored content; the
 * app decodes a missing one as empty so older packs still load. Checks that need every unit (earlier
 * prerequisites, `skippableBy` runs, quick check pool size) live in `checkUnitGraph` in pack.ts.
 */
export const UnitSchema = z
  .object({
    id: z.string().min(1),
    trackId: z.string().min(1).optional(),
    title: z.string().min(1),
    concepts: z.array(z.string().min(1)),
    basedOn: z.array(BasedOnSchema),
    lessonIds: z.array(z.string().min(1)),
    checkpointLessonId: z.string().min(1).optional(),
    bossLessonId: z.string().min(1).optional(),
    prerequisites: z.array(z.string().min(1)).refine(noRepeats, { message: "prerequisites must not repeat" }),
    skippableBy: z.array(LearnerProfileSchema).refine(noRepeats, { message: "skippableBy must not repeat" }),
  })
  .strict()
  .refine((u) => !u.prerequisites.includes(u.id), {
    message: "a unit can't be its own prerequisite",
    path: ["prerequisites"],
  });
export type Unit = z.infer<typeof UnitSchema>;
