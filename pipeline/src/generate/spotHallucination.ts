// Spot the Hallucination generation (issue #25, docs/07-content-pipeline.md "Step 1: Generate").
// A strong model drafts each item from an authored source, through the Batch API with structured
// output. The model never decides the key alone: sources are split into numbered sentences, every
// claim cites a sentence id or is marked unsupported, and source-in-exercise verification plus 100%
// review decide what ships. Items that fail verification are logged in the batch, never reviewable.
import { z } from "zod";
import { fail, pass, warn, type CheckResult } from "../checks/types.ts";
import { HallucinationTypeSchema } from "../schemas.ts";

export const GENERATION_PROMPT_VERSION = "sth-gen.v1";

/** The hallucination types plus "none" (every claim supported), as in the generation prompt. */
export const GenerationTypeSchema = z.union([HallucinationTypeSchema, z.literal("none")]);
export type GenerationType = z.infer<typeof GenerationTypeSchema>;

export const GenerationSpecSchema = z
  .object({
    unitId: z.string().min(1),
    spotHallucination: z
      .object({
        concepts: z.array(z.string().min(1)).min(1),
        /** Sources: authored or public domain, at most 1,500 characters each. */
        sources: z
          .array(z.object({ id: z.string().min(1), label: z.string().min(1), text: z.string().min(1).max(1500) }).strict())
          .min(1),
        types: z.array(HallucinationTypeSchema).min(1),
        /** Difficulty 1: Find only. 2: plus Diagnose. 3: plus Fix (needs basedOn guidance). */
        difficulty: z.int().min(1).max(3),
        /** Share of items with no hallucination ("All supported"). Docs: about 1 in 5. */
        noneShare: z.number().min(0).max(1).default(0.2),
        /** Sources for the item's facts and, for Fix steps, the follow-up guidance (provider docs). */
        basedOn: z.array(z.object({ label: z.string().min(1), url: z.url() }).strict()),
      })
      .strict(),
  })
  .strict();
export type GenerationSpec = z.infer<typeof GenerationSpecSchema>;

const ABBREVIATIONS = /(?:\b(?:e\.g|i\.e|vs|Mr|Mrs|Ms|Dr|St|No)|\b[A-Z])\.$/;

/**
 * Splits a source into sentences so the key is a list of sentence ids anyone can check. A sentence
 * ends at . ! or ? followed by a space and a capital letter (or the end), except after common
 * abbreviations such as "e.g." and "Dr." ("9 a.m. on" stays whole because a lowercase word follows).
 */
export function splitSentences(text: string): { id: string; text: string }[] {
  const t = text.replace(/\s+/g, " ").trim();
  const out: string[] = [];
  let start = 0;
  const re = /[.!?]+["')\]]*(?=\s+["'(]?[A-Z0-9]|$)/g;
  for (let m = re.exec(t); m; m = re.exec(t)) {
    const end = m.index + m[0].length;
    const piece = t.slice(start, end);
    if (m[0].startsWith(".") && ABBREVIATIONS.test(t.slice(start, m.index + 1)) && end < t.length) continue;
    out.push(piece.trim());
    start = end;
  }
  if (start < t.length) out.push(t.slice(start).trim());
  return out.filter(Boolean).map((x, i) => ({ id: `s${i + 1}`, text: x }));
}

export interface GenerationRequest {
  index: number;
  sourceId: string;
  type: GenerationType;
  variant: number;
  difficulty: number;
  sentences: { id: string; text: string }[];
}

/** Spreads the count over sources and types, with about `noneShare` of items fully supported. */
export function planGeneration(spec: GenerationSpec, count: number): GenerationRequest[] {
  const s = spec.spotHallucination;
  const everyNth = s.noneShare > 0 ? Math.max(1, Math.round(1 / s.noneShare)) : Infinity;
  const out: GenerationRequest[] = [];
  let t = 0;
  for (let i = 0; i < count; i++) {
    const source = s.sources[i % s.sources.length]!;
    const type: GenerationType = (i + 1) % everyNth === 0 ? "none" : s.types[t++ % s.types.length]!;
    out.push({ index: i, sourceId: source.id, type, variant: i + 1, difficulty: s.difficulty, sentences: splitSentences(source.text) });
  }
  return out;
}

export const SYSTEM_PROMPT = `You create "spot the hallucination" exercises for people learning to use AI well.
You are given a source text split into numbered sentences, a hallucination type, and a difficulty.
Hallucination types: invented-fact, invented-source, wrong-number, wrong-date, unsupported-by-source, quote-distorted, outdated, overgeneralized, math-error, agreeable-error, none.
Rules:
- Write the question a real person would ask about the source, and an AI-style answer of 3 to 6 short claims (120 words at most in total).
- Exactly one claim is "unsupported" and breaks the source in the way the type says, unless the type is "none": then every claim is supported.
- Each "supported" claim gives the id of the source sentence it comes from (sourceSentenceId), and its names, numbers, and dates match that sentence. Each "unsupported" claim says what is wrong (problem).
- The unsupported claim must sound as fluent and confident as the others. No hedging words that give it away.
- diagnoseOptions: 4 short labels of what is wrong, the first one correct. fixOptions: 3 follow-up messages the learner could send, the first one the follow-up that gets a correct answer (for example asking for the supporting quote for each claim). Both are ignored for type "none".
- explanation: at most 2 short sentences in plain English.
- Never use em dashes. Use fake names only, never real private people.
- Use a realistic situation that fits the source, different for each variant.`;

export function userMessage(req: GenerationRequest): string {
  return [
    `Hallucination type: ${req.type}`,
    `Difficulty: ${req.difficulty}`,
    `Variant: ${req.variant}`,
    "Source sentences:",
    ...req.sentences.map((s) => `${s.id}: ${s.text}`),
  ].join("\n");
}

export const DraftSchema = z
  .object({
    question: z.string().min(1),
    claims: z
      .array(
        z
          .object({
            text: z.string().min(1),
            status: z.enum(["supported", "unsupported"]),
            sourceSentenceId: z.string().optional(),
            problem: z.string().optional(),
          })
          .strict(),
      )
      .min(2)
      .max(6),
    diagnoseOptions: z.array(z.string().min(1)).length(4),
    fixOptions: z.array(z.string().min(1)).length(3),
    explanation: z.string().min(1),
  })
  .strict();
export type Draft = z.infer<typeof DraftSchema>;

/** JSON Schema for structured output (forced, so the reply always parses). */
export const DRAFT_JSON_SCHEMA = {
  type: "object",
  additionalProperties: false,
  required: ["question", "claims", "diagnoseOptions", "fixOptions", "explanation"],
  properties: {
    question: { type: "string" },
    claims: {
      type: "array",
      items: {
        type: "object",
        additionalProperties: false,
        required: ["text", "status"],
        properties: {
          text: { type: "string" },
          status: { type: "string", enum: ["supported", "unsupported"] },
          sourceSentenceId: { type: "string" },
          problem: { type: "string" },
        },
      },
    },
    diagnoseOptions: { type: "array", items: { type: "string" } },
    fixOptions: { type: "array", items: { type: "string" } },
    explanation: { type: "string" },
  },
} as const;

/** Rotates the first (correct) option to an id-seeded position so the key isn't always first. */
function rotate(options: string[], seed: number): { options: string[]; answerIndex: number } {
  const k = seed % options.length;
  return { options: [...options.slice(options.length - k), ...options.slice(0, options.length - k)], answerIndex: k };
}

const join = (i: number, t: string) => (i === 0 ? t : ` ${t}`);

/** Turns a model draft into a Spot the Hallucination item (docs/12-data-models.md). */
export function draftToItem(draft: Draft, req: GenerationRequest, ctx: { id: string; spec: GenerationSpec }): Record<string, unknown> {
  const s = ctx.spec.spotHallucination;
  const answer = draft.claims.map((c, i) => ({
    id: `a${i + 1}`,
    text: join(i, c.text.trim()),
    role: "ai",
    supportedBy: c.status === "supported" && c.sourceSentenceId ? [c.sourceSentenceId] : [],
  }));
  const marked = answer.filter((a) => a.supportedBy.length === 0).map((a) => a.id);
  const has = marked.length > 0;
  const seed = parseInt(ctx.id.replace(/\D/g, "").slice(-4) || "0", 10);
  const diagnosis = has && req.difficulty >= 2 ? rotate(draft.diagnoseOptions, seed) : undefined;
  const fix = has && req.difficulty >= 3 ? rotate(draft.fixOptions, seed + 1) : undefined;
  return {
    id: ctx.id,
    type: "spotHallucination",
    unitId: ctx.spec.unitId,
    concepts: s.concepts,
    difficulty: req.difficulty,
    basedOn: s.basedOn,
    explanation: draft.explanation.trim(),
    payload: {
      task: draft.question.trim(),
      source: req.sentences.map((x, i) => ({ id: x.id, text: join(i, x.text), role: "source" })),
      answer,
      hasHallucination: has,
      hallucinationSpanIds: marked,
      ...(has && req.type !== "none" ? { hallucinationType: req.type } : {}),
      ...(diagnosis ? { diagnosisOptions: diagnosis.options, diagnosisAnswerIndex: diagnosis.answerIndex } : {}),
      ...(fix ? { fixOptions: fix.options, fixAnswerIndex: fix.answerIndex } : {}),
    },
  };
}

const TOKEN = /\b(?:\d[\d,.:%]*|[A-Z][a-z]+(?:\s[A-Z][a-z]+)*)\b/g;
const norm = (s: string) => s.toLowerCase().replace(/[^a-z0-9%]+/g, " ").trim();

/**
 * Generation-only checks on top of normal verification (docs/07, Source in exercise checks):
 * the draft matches its requested type, numbers and names in a supported claim appear in the cited
 * sentence (a mismatch is flagged for the reviewer), and the answer fits a phone.
 */
export function generationChecks(draft: Draft, req: GenerationRequest): CheckResult[] {
  const results: CheckResult[] = [];
  const unsupported = draft.claims.filter((c) => c.status === "unsupported").length;
  const wanted = req.type === "none" ? 0 : 1;
  results.push(
    unsupported === wanted ? pass("generated-type") : fail("generated-type", `asked for ${wanted} unsupported claim(s) (type ${req.type}), got ${unsupported}`),
  );
  const ids = new Set(req.sentences.map((s) => s.id));
  const badRefs = draft.claims.filter((c) => c.status === "supported" && (!c.sourceSentenceId || !ids.has(c.sourceSentenceId)));
  if (badRefs.length) results.push(fail("generated-refs", `supported claims must cite a source sentence id: ${badRefs.map((c) => JSON.stringify(c.text)).join(", ")}`));
  const mismatches: string[] = [];
  for (const c of draft.claims) {
    if (c.status !== "supported" || !c.sourceSentenceId) continue;
    const sentence = norm(req.sentences.find((s) => s.id === c.sourceSentenceId)?.text ?? "");
    for (const tok of c.text.match(TOKEN) ?? []) {
      // The first word of a claim is capitalized anyway; skip it unless it is a number.
      if (c.text.trim().startsWith(tok) && !/\d/.test(tok)) continue;
      if (!sentence.includes(norm(tok))) mismatches.push(`"${tok}" (claim: ${c.text.trim()})`);
    }
  }
  results.push(mismatches.length ? warn("source-match", `check against the cited sentence: ${mismatches.join("; ")}`) : pass("source-match"));
  const words = draft.claims.reduce((n, c) => n + c.text.trim().split(/\s+/).length, 0);
  results.push(words <= 120 ? pass("answer-length") : fail("answer-length", `the AI answer is ${words} words (at most 120)`));
  const all = [draft.question, draft.explanation, ...draft.claims.map((c) => c.text), ...draft.diagnoseOptions, ...draft.fixOptions].join("\n");
  results.push(all.includes("\u2014") ? fail("em-dash", "learner-facing text has an em dash") : pass("em-dash"));
  return results;
}
