import { describe, expect, it } from "vitest";
import { nextItemId } from "../src/drafts.ts";
import { buildThePromptFallback, keyPosition, multipleChoiceFallback, splitPrompt } from "../src/fallbacks.ts";
import { checkLesson, isLesson } from "../src/lessons.ts";
import { AuthoredPromptDuelGoalSchema, AuthoredRubricItemSchema, type ExerciseIndexEntry, type LiveKind } from "../src/live.ts";
import { PINNED_MODELS } from "../src/runs/models.ts";
import { buildThePromptJobs } from "../src/runs/prompts.ts";
import { ExerciseSchema } from "../src/schemas.ts";

const based = [{ label: "Doc", url: "https://example.test/doc" }];
const rubric = AuthoredRubricItemSchema.parse({
  id: "tib_u99_0001",
  question: "Why check a citation the AI gives you?",
  referenceExplanation: "The AI can write a real-looking citation that doesn't exist, so open it before you trust it.",
  keyIdeas: ["citations can be made up"],
  misconceptions: ["citations from AI are always real", "only old models make up sources"],
  fallbackId: "mc_u99_0001",
});
const goal = AuthoredPromptDuelGoalSchema.parse({
  id: "pd_u99_0001",
  unitId: "u99",
  goal: "Three bullets for the boss.",
  source: [{ id: "e1", text: "Photos due Friday.", role: "source" }],
  maxPromptChars: 400,
  chips: null,
  requirements: [{ id: "r1", label: "3 bullets", kind: "bulletCount", equals: 3 }],
  rubric: { keyIdeas: ["asks for bullets"], version: "pd-rubric.v1" },
  referencePrompt: "Summarize this for my boss in exactly 3 bullet points, under 50 words. Keep the deadline.",
  weakPrompts: ["summarize this"],
  fallbackId: "btp_u99_0001",
});

describe("multiple choice fallback (Teach It Back, Explain)", () => {
  it("uses the reference explanation as the key and misconceptions as distractors", () => {
    const item = multipleChoiceFallback(rubric, { id: "mc_u99_0001", unitId: "u99", concepts: ["citations"], basedOn: based });
    const parsed = ExerciseSchema.parse(item);
    if (parsed.type !== "multipleChoice") throw new Error("type");
    expect(parsed.payload.options[parsed.payload.answerIndex]).toBe(rubric.referenceExplanation);
    expect(parsed.payload.options).toContain("Citations from AI are always real.");
    expect(parsed.payload.answerIndex).toBe(keyPosition("mc_u99_0001", 3));
  });
  it("needs at least 2 misconceptions", () => {
    expect(() => multipleChoiceFallback({ ...rubric, misconceptions: ["one"] }, { id: "x", unitId: "u99", concepts: ["c"], basedOn: [] })).toThrow(/2 misconceptions/);
  });
});

describe("Build the Prompt fallback (Prompt Duel)", () => {
  const record = {
    exerciseId: "pd_u99_0001",
    recordedAt: "2026-12-18T10:00:00Z",
    runs: PINNED_MODELS.flatMap((m) => [
      { model: m.id, option: "reference", outputs: [{ text: "prose" }, { text: "- a\n- b\n- c" }] },
      { model: m.id, option: "weak-0", outputs: [{ text: "- a\n- b\n- c" }, { text: "just prose" }] },
    ]),
  };
  it("builds a valid item whose key prompt is the source plus the reference prompt", () => {
    const item = buildThePromptFallback(goal, { id: "btp_u99_0001", unitId: "u99", concepts: ["format"], basedOn: based, record, pinned: PINNED_MODELS.map((m) => m.id) });
    const parsed = ExerciseSchema.parse(item);
    if (parsed.type !== "buildThePrompt") throw new Error("type");
    const key = buildThePromptJobs(parsed.id, parsed.payload)[0]!.prompt.messages[0]!.content;
    expect(key).toBe("Here is the text: Photos due Friday. Summarize this for my boss in exactly 3 bullet points under 50 words. Keep the deadline.");
    expect(parsed.payload.recordedOutputs).toEqual([
      { chipIds: ["c0", "c1", "c2", "c3"], text: "- a\n- b\n- c" },
      { chipIds: ["w1"], text: "just prose" },
    ]);
    expect(parsed.payload.checks).toEqual(goal.requirements);
  });
  it("splits prompts into sentences and clauses", () => {
    expect(splitPrompt("Do A, then B. Keep C!")).toEqual(["Do A", "then B.", "Keep C!"]);
  });
  it("needs a weak prompt for a distractor chip", () => {
    expect(() => buildThePromptFallback({ ...goal, weakPrompts: [] }, { id: "x", unitId: "u99", concepts: ["c"], basedOn: [] })).toThrow(/weak prompt/);
  });
});

describe("draft ids", () => {
  it("takes the next free number per prefix and unit", () => {
    expect(nextItemId("mc", "u05", ["mc_u05_0009", "mc_u05_0002", "mc_u06_0040", "sth_u05_0011"])).toBe("mc_u05_0010");
    expect(nextItemId("btp", "u03", [])).toBe("btp_u03_0001");
  });
});

describe("lesson live steps", () => {
  const exercises = new Map<string, ExerciseIndexEntry>([["mc_u99_0001", { type: "multipleChoice", unitId: "u99" }]]);
  const live = new Map<LiveKind, Set<string>>([["teachItBack", new Set(["tib_u99_0001"])]]);
  const lesson = (ref: Record<string, unknown>) => ({ id: "u99-l01", unitId: "u99", exercises: [{ kind: "static", id: "mc_u99_0001" }, ref] });
  it("recognizes lesson files", () => {
    expect(isLesson(lesson({}))).toBe(true);
    expect(isLesson({ id: "x", type: "multipleChoice" })).toBe(false);
  });
  it("rejects a live step with a missing or invalid fallback", () => {
    const ok = checkLesson(lesson({ kind: "live", type: "teachItBack", exerciseId: "tib_u99_0001", fallbackId: "mc_u99_0001" }), exercises, live);
    expect(ok[0]!.status).toBe("pass");
    const missing = checkLesson(lesson({ kind: "live", type: "teachItBack", exerciseId: "tib_u99_0001" }), exercises, live);
    expect(missing[0]!.message).toMatch(/without a fallbackId/);
    const wrong = checkLesson(lesson({ kind: "live", type: "teachItBack", exerciseId: "tib_u99_0002", fallbackId: "mc_u98_0001" }), exercises, live);
    expect(wrong[0]!.message).toMatch(/no definition in content\/live.*not a static exercise in unit u99/);
  });
});

describe("pnpm content verify on lessons", () => {
  it("rejects a lesson with a missing fallback", async () => {
    const { spawnSync } = await import("node:child_process");
    const path = await import("node:path");
    const { FIXTURES } = await import("./helpers.ts");
    const r = spawnSync(process.execPath, ["--import", "tsx", path.join("src", "cli.ts"), "verify", "--path", path.join(FIXTURES, "lessons", "missing-fallback.json")], {
      cwd: path.resolve(FIXTURES, "..", ".."),
      encoding: "utf8",
    });
    expect(r.status).toBe(1);
    expect(r.stdout).toMatch(/FAIL {2}u01-l99 {2}\(lesson\)/);
    expect(r.stdout).toMatch(/without a fallbackId/);
  });
});
