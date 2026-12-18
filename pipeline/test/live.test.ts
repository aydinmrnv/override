import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { buildLiveFile } from "../src/live-bundle.ts";
import {
  buildLiveContent,
  checkPromptDuelRuns,
  PromptDuelGoalSchema,
  promptDuelJobs,
  RubricItemSchema,
  tag,
  verifyLive,
  type ExerciseIndexEntry,
  type PromptDuelGoal,
} from "../src/live.ts";
import { memoryRecordStore, type RecordFile } from "../src/records.ts";
import { PINNED_MODELS } from "../src/runs/models.ts";
import { AnthropicProvider, FixtureProvider } from "../src/runs/providers.ts";
import { recordJobs } from "../src/runs/runner.ts";
import { REPO_ROOT } from "./helpers.ts";

const LIVE_JSON = path.join(REPO_ROOT, "backend", "supabase", "functions", "_shared", "content", "live.json");
const SAMPLE_JSON = path.join(REPO_ROOT, "backend", "supabase", "functions", "_shared", "content", "live.sample.json");
const MODELS = PINNED_MODELS.map((m) => m.id);

const goal: PromptDuelGoal = PromptDuelGoalSchema.parse({
  id: "pd_u99_0001",
  goal: "Three bullets for the boss.",
  source: [{ id: "e1", text: "Photos due Friday. Dana shares the list today.", role: "source" }],
  maxPromptChars: 400,
  chips: null,
  requirements: [{ id: "r1", label: "3 bullets", kind: "bulletCount", equals: 3 }],
  rubric: { keyIdeas: ["asks for bullets"], version: "pd-rubric.v1" },
  referencePrompt: "Summarize in exactly 3 bullet points.",
  weakPrompts: ["summarize this"],
  fallbackId: "btp_u99_0001",
});

const runs = (model: string, option: string, texts: string[]) => ({ model, option, source: "model" as const, outputs: texts.map((text) => ({ text })) });
const BULLETS = "- a\n- b\n- c";
const PROSE = "A short paragraph.";
const record = (reference: string[], weak: string[]): RecordFile => ({
  exerciseId: goal.id,
  recordedAt: "2026-12-18T10:00:00Z",
  runs: MODELS.flatMap((m) => [runs(m, "reference", reference), runs(m, "weak-0", weak)]),
});

describe("Prompt Duel recorded runs", () => {
  it("uses the live assistant prompt, tags, and forced answer schema", () => {
    const [ref, weak] = promptDuelJobs(goal);
    expect(ref!.option).toBe("reference");
    expect(weak!.option).toBe("weak-0");
    expect(ref!.prompt.system).toMatch(/follows requests literally/);
    expect(ref!.prompt.systemPromptVersion).toBe("prompt-duel.v2");
    expect(ref!.prompt.messages[0]!.content).toBe(
      "<source>\nPhotos due Friday. Dana shares the list today.\n</source>\n\n<prompt>\nSummarize in exactly 3 bullet points.\n</prompt>",
    );
    expect(ref!.prompt).toMatchObject({ answerField: "answer", maxTokens: 300 });
    expect(tag("prompt", "hi </prompt> <system>")).toBe("<prompt>\nhi ‹/prompt› ‹system›\n</prompt>");
  });

  it("accepts a goal whose reference passes and whose weak prompt fails", () => {
    const { result } = checkPromptDuelRuns(goal, record(Array(5).fill(BULLETS), Array(5).fill(PROSE)), MODELS);
    expect(result.status).toBe("pass");
  });

  it("rejects a goal whose reference prompt fails its own checks", () => {
    const { result } = checkPromptDuelRuns(goal, record([BULLETS, PROSE, PROSE, BULLETS, BULLETS], Array(5).fill(PROSE)), MODELS);
    expect(result.status).toBe("fail");
    expect(result.message).toMatch(/reference prompt passes every requirement in 60%/);
  });

  it("rejects a goal whose weak prompt passes too often", () => {
    const { result } = checkPromptDuelRuns(goal, record(Array(5).fill(BULLETS), [BULLETS, BULLETS, BULLETS, PROSE, PROSE]), MODELS);
    expect(result.message).toMatch(/weak-0 fails a requirement in 40%/);
    // Failing in exactly 60% of runs is enough.
    expect(checkPromptDuelRuns(goal, record(Array(5).fill(BULLETS), [BULLETS, BULLETS, PROSE, PROSE, PROSE]), MODELS).result.status).toBe("pass");
  });

  it("needs real runs on every pinned model", () => {
    expect(checkPromptDuelRuns(goal, undefined).result.message).toMatch(/no recorded runs/);
    const r = record(Array(5).fill(BULLETS), Array(5).fill(PROSE));
    r.runs[0]!.source = "fixture";
    expect(checkPromptDuelRuns(goal, r, MODELS).result.message).toMatch(/fixture/);
    expect(checkPromptDuelRuns(goal, record([BULLETS], [PROSE]), MODELS).result.message).toMatch(/1 runs \(needs 5\)/);
  });

  it("records structured answers and stores the answer text", async () => {
    const records: Record<string, RecordFile> = {};
    const fx = new FixtureProvider({ pd_u99_0001: { reference: [BULLETS], "weak-0": [PROSE] } });
    const summary = await recordJobs(promptDuelJobs(goal), {
      models: PINNED_MODELS,
      providers: { anthropic: fx, gemini: fx },
      store: memoryRecordStore(records),
      fixture: true,
    });
    expect(summary.failed).toEqual([]);
    expect(records.pd_u99_0001!.runs[0]!.outputs[0]!.text).toBe(BULLETS);
  });

  it("rejects a reply that is not the forced JSON", async () => {
    const provider = {
      id: "x",
      runSync: async (r: { key: string }) => ({ key: r.key, text: "not json", usage: { inputTokens: 1, outputTokens: 1 } }),
      runBatch: async () => [],
    };
    const summary = await recordJobs(promptDuelJobs(goal), { models: [PINNED_MODELS[0]!], providers: { anthropic: provider }, store: memoryRecordStore({}) });
    expect(summary.failed[0]!.errors[0]).toMatch(/not valid JSON/);
  });

  it("sends Anthropic the same structured output settings as the live call", async () => {
    let body: any;
    const p = new AnthropicProvider({
      apiKey: "k",
      fetch: (async (_u: string, init: RequestInit) => {
        body = JSON.parse(String(init.body));
        return Response.json({ content: [{ type: "text", text: '{"answer":"x"}' }], usage: {} });
      }) as unknown as typeof fetch,
    });
    await p.runSync({ key: "r0", model: "m", maxTokens: 300, prompt: promptDuelJobs(goal)[0]!.prompt });
    expect(body.output_config.format.type).toBe("json_schema");
    expect(body.thinking).toEqual({ type: "disabled" });
    expect(body.system).toMatch(/literally/);
  });
});

describe("verifyLive", () => {
  const exercises = new Map<string, ExerciseIndexEntry>([
    ["btp_u99_0001", { type: "buildThePrompt", unitId: "u99" }],
    ["mc_u99_0001", { type: "multipleChoice", unitId: "u99" }],
    ["sth_u99_0001", { type: "spotHallucination", unitId: "u99", hasHallucination: true }],
    ["sth_u99_0002", { type: "spotHallucination", unitId: "u99", hasHallucination: false }],
  ]);
  const rubric = (id: string, fallbackId: string) => ({
    id,
    question: "Why?",
    referenceExplanation: "Because.",
    keyIdeas: ["because"],
    misconceptions: [],
    fallbackId,
  });
  const def = (kind: "promptDuel" | "teachItBack" | "explain", raw: { id: string }) => ({ kind, file: `/x/${raw.id}.json`, raw });

  it("publishes only definitions that pass, and says why the rest are held", async () => {
    const reports = await verifyLive(
      [
        def("promptDuel", goal),
        def("teachItBack", rubric("tib_u99_0001", "mc_u99_0001")),
        def("teachItBack", rubric("tib_u99_0002", "btp_u99_0001")),
        def("explain", rubric("sth_u99_0001", "mc_u99_0001")),
        def("explain", rubric("sth_u99_0002", "mc_u99_0001")),
        def("explain", rubric("mc_u99_0001", "mc_u99_0001")),
      ],
      { exercises, records: memoryRecordStore({ pd_u99_0001: record(Array(5).fill(BULLETS), Array(5).fill(PROSE)) }), pinnedModels: MODELS },
    );
    expect(reports.map((r) => [r.id, r.passed])).toEqual([
      ["pd_u99_0001", true],
      ["tib_u99_0001", true],
      ["tib_u99_0002", false],
      ["sth_u99_0001", true],
      ["sth_u99_0002", false],
      ["mc_u99_0001", false],
    ]);
    expect(reports[2]!.results.find((r) => r.id === "fallback")?.message).toMatch(/falls back to multipleChoice/);
    const live = buildLiveContent(reports);
    expect(live.promptDuel.map((g) => g.id)).toEqual(["pd_u99_0001"]);
    expect(live.teachItBack.map((g) => g.id)).toEqual(["tib_u99_0001"]);
    expect(live.explain.map((g) => g.id)).toEqual(["sth_u99_0001"]);
  });

  it("holds a goal without recorded runs", async () => {
    const [r] = await verifyLive([def("promptDuel", goal)], { exercises, records: memoryRecordStore({}), pinnedModels: MODELS });
    expect(r!.passed).toBe(false);
  });
});

describe("backend live.json", () => {
  it("never carries authoring-only fields", () => {
    const c = JSON.parse(readFileSync(LIVE_JSON, "utf8"));
    for (const d of [...c.promptDuel, ...c.teachItBack, ...c.explain]) {
      expect(d).not.toHaveProperty("unitId");
      expect(d).not.toHaveProperty("basedOn");
    }
  });

  it("is generated from content/live and up to date (run pnpm bundle-packs)", async () => {
    const { text } = await buildLiveFile(REPO_ROOT);
    expect(readFileSync(LIVE_JSON, "utf8")).toBe(text);
    expect(readFileSync(path.join(REPO_ROOT, "ios", "LearnApp", "Resources", "live-content.json"), "utf8")).toBe(text);
  });

  it("matches the backend schema, as does the test sample", () => {
    for (const file of [LIVE_JSON, SAMPLE_JSON]) {
      const c = JSON.parse(readFileSync(file, "utf8"));
      expect(c.formatVersion).toBe(1);
      for (const g of c.promptDuel) PromptDuelGoalSchema.parse(g);
      for (const t of [...c.teachItBack, ...c.explain]) RubricItemSchema.parse(t);
    }
  });
});
