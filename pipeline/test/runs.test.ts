import { spawnSync } from "node:child_process";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { appendRuns, currentRuns, memoryRecordStore, type RecordFile } from "../src/records.ts";
import { loadPinnedModels, PINNED_MODELS, runCostUSD } from "../src/runs/models.ts";
import { buildThePromptChips, buildThePromptJobs, pickBetterPromptJobs, predictAISaysJobs } from "../src/runs/prompts.ts";
import { AnthropicProvider, FixtureProvider, GeminiProvider, findInlinedResponses } from "../src/runs/providers.ts";
import { estimate, itemsRecordedOn, recordJobs } from "../src/runs/runner.ts";
import { BuildThePromptPayloadSchema, PickBetterPromptPayloadSchema, PredictAISaysPayloadSchema } from "../src/schemas.ts";
import { verifyItemDetailed } from "../src/verify.ts";
import { FIXTURES, offlineLinks, printed } from "./helpers.ts";

const pbp = PickBetterPromptPayloadSchema.parse({
  goal: "Get 3 bullets.",
  options: ["Summarize in exactly 3 bullet points.", "Tell me about it."],
  answerIndex: 0,
  whyBetter: "Names the format.",
  checks: [{ id: "k1", label: "3 bullets", kind: "bulletCount", equals: 3 }],
});
const pbpItem = {
  id: "pbp_u99_0001",
  type: "pickBetterPrompt",
  unitId: "u99",
  concepts: ["format"],
  difficulty: 1,
  basedOn: [],
  explanation: "Naming the format gets that format back.",
  payload: pbp,
};
const MODELS = PINNED_MODELS.map((m) => m.id);
const fixtureOutputs = { pbp_u99_0001: { "0": ["- a\n- b\n- c"], "1": ["Just a paragraph."] } };
const fixed = () => new Date("2026-12-18T10:00:00Z");

describe("prompts to record", () => {
  it("records every Pick the Better Prompt option, after any follow-up conversation", () => {
    expect(pickBetterPromptJobs("x", pbp).map((j) => j.prompt.messages)).toEqual([
      [{ role: "user", content: "Summarize in exactly 3 bullet points." }],
      [{ role: "user", content: "Tell me about it." }],
    ]);
    const followUp = PickBetterPromptPayloadSchema.parse({
      ...pbp,
      mode: "followUp",
      conversation: [
        { role: "user", text: "Write a bio." },
        { role: "ai", text: "Here is a bio." },
      ],
    });
    expect(pickBetterPromptJobs("x", followUp)[1]!.prompt.messages).toEqual([
      { role: "user", content: "Write a bio." },
      { role: "assistant", content: "Here is a bio." },
      { role: "user", content: "Tell me about it." },
    ]);
  });

  it("assembles Build the Prompt key and distractor prompts from chips", () => {
    const p = BuildThePromptPayloadSchema.parse({
      goal: "Polite reminder.",
      slots: [
        { id: "goal", label: "Goal", required: true, accepted: ["c1"] },
        { id: "fmt", label: "Format", required: false, accepted: ["c2", "c3"] },
      ],
      chips: [
        { id: "c1", text: "Write a reminder that the invoice is late" },
        { id: "c2", text: "as an email" },
        { id: "c3", text: "under 100 words" },
        { id: "c4", text: "make it good" },
        { id: "c5", text: "here are their bank details", never: true },
      ],
      checks: [{ id: "k1", label: "Short", kind: "wordCount", max: 100 }],
    });
    expect(buildThePromptChips(p)).toEqual({ key: ["c1", "c2"], distractor: ["c4"] });
    const jobs = buildThePromptJobs("btp", p);
    expect(jobs.map((j) => [j.option, j.prompt.messages[0]!.content])).toEqual([
      ["key", "Write a reminder that the invoice is late as an email"],
      ["distractor", "make it good"],
    ]);
  });

  it("turns Predict What the AI Will Say spans into chat turns", () => {
    const p = PredictAISaysPayloadSchema.parse({
      spans: [
        { id: "p1", text: "Give me 3 sources.", role: "user" },
        { id: "p2", text: "With links.", role: "user" },
      ],
      question: "What will it do?",
      options: ["a", "b", "c"],
      answerIndex: 0,
      recordedOutput: { model: "m", text: "t" },
    });
    expect(predictAISaysJobs("pws", p)[0]!.prompt.messages).toEqual([{ role: "user", content: "Give me 3 sources. With links." }]);
    expect(() => predictAISaysJobs("pws", { ...p, requiresTools: true })).toThrow(/tool/);
  });
});

describe("pinned models and cost", () => {
  it("defaults to the backend's live models and rejects aliases", () => {
    expect(MODELS).toEqual(["claude-haiku-5-5", "gemini-2.5-flash-lite"]);
    expect(() => loadPinnedModels(JSON.stringify([{ ...PINNED_MODELS[0], id: "claude-haiku-latest" }]))).toThrow(/alias/);
  });
  it("applies the batch discount", () => {
    const m = PINNED_MODELS[0]!;
    expect(runCostUSD(m, { inputTokens: 1_000_000, outputTokens: 1_000_000 }, false)).toBeCloseTo(0.6);
    expect(runCostUSD(m, { inputTokens: 1_000_000, outputTokens: 1_000_000 }, true)).toBeCloseTo(0.3);
  });
  it("estimates a run without sending anything", () => {
    const e = estimate(pickBetterPromptJobs("x", pbp), PINNED_MODELS);
    expect(e).toMatchObject({ items: 1, prompts: 2, requests: 20 });
    expect(e.totalCostUSD).toBeGreaterThan(0);
  });
});

/** A fetch stub that answers by URL suffix and records what was sent. */
function stubFetch(routes: Record<string, (body: any) => unknown>) {
  const calls: { url: string; body: any }[] = [];
  const impl = (async (url: string | URL, init?: RequestInit) => {
    const u = String(url);
    const body = init?.body ? JSON.parse(String(init.body)) : undefined;
    calls.push({ url: u, body });
    const route = Object.keys(routes).find((k) => u.endsWith(k));
    if (!route) return new Response("not found", { status: 404 });
    const out = routes[route]!(body);
    return typeof out === "string" ? new Response(out) : Response.json(out);
  }) as typeof fetch;
  return { impl, calls };
}

const req = (key: string) => ({ key, model: "m", maxTokens: 50, prompt: { systemPromptVersion: "none", messages: [{ role: "user" as const, content: "hi" }] } });

describe("Anthropic provider", () => {
  it("runs sync messages and reads usage", async () => {
    const f = stubFetch({ "/v1/messages": () => ({ content: [{ type: "text", text: "hello" }], usage: { input_tokens: 5, output_tokens: 2 } }) });
    const p = new AnthropicProvider({ apiKey: "k", fetch: f.impl });
    expect(await p.runSync(req("r0"))).toEqual({ key: "r0", text: "hello", usage: { inputTokens: 5, outputTokens: 2 } });
    expect(f.calls[0]!.body).toEqual({ model: "m", max_tokens: 50, messages: [{ role: "user", content: "hi" }] });
  });

  it("creates a batch, polls until it ends, and matches results by custom_id", async () => {
    let polls = 0;
    const f = stubFetch({
      "/v1/messages/batches": () => ({ id: "b1", processing_status: "in_progress" }),
      "/v1/messages/batches/b1": () => ({ processing_status: ++polls < 2 ? "in_progress" : "ended", results_url: "https://api.anthropic.com/v1/messages/batches/b1/results" }),
      "/b1/results": () =>
        [
          { custom_id: "r1", result: { type: "errored", error: { type: "overloaded" } } },
          { custom_id: "r0", result: { type: "succeeded", message: { content: [{ type: "text", text: "ok" }], usage: { input_tokens: 3, output_tokens: 1 } } } },
        ]
          .map((x) => JSON.stringify(x))
          .join("\n"),
    });
    const p = new AnthropicProvider({ apiKey: "k", fetch: f.impl });
    const out = await p.runBatch([req("r0"), req("r1")], { sleep: async () => {} });
    expect(out[0]).toMatchObject({ key: "r0", text: "ok" });
    expect(out[1]!.error).toMatch(/errored/);
    expect(f.calls[0]!.body.requests[0]).toMatchObject({ custom_id: "r0", params: { model: "m" } });
  });
});

describe("Gemini provider", () => {
  it("runs generateContent and counts thinking tokens as output", async () => {
    const f = stubFetch({
      "/models/m:generateContent": () => ({
        candidates: [{ content: { parts: [{ text: "hm", thought: true }, { text: "yo" }] } }],
        usageMetadata: { promptTokenCount: 4, candidatesTokenCount: 1, thoughtsTokenCount: 2 },
      }),
    });
    const p = new GeminiProvider({ apiKey: "k", fetch: f.impl });
    expect(await p.runSync(req("r0"))).toEqual({ key: "r0", text: "yo", usage: { inputTokens: 4, outputTokens: 3 } });
  });

  it("runs an inline batch and reads inlined responses", async () => {
    let polls = 0;
    const done = {
      name: "batches/9",
      metadata: { state: "JOB_STATE_SUCCEEDED" },
      response: {
        inlinedResponses: {
          inlinedResponses: [
            { metadata: { key: "r1" }, response: { candidates: [{ content: { parts: [{ text: "second" }] } }] } },
            { metadata: { key: "r0" }, response: { candidates: [{ content: { parts: [{ text: "first" }] } }] } },
          ],
        },
      },
    };
    const f = stubFetch({
      "/models/m:batchGenerateContent": () => ({ name: "batches/9" }),
      "/batches/9": () => (++polls < 2 ? { name: "batches/9", metadata: { state: "JOB_STATE_RUNNING" } } : done),
    });
    const p = new GeminiProvider({ apiKey: "k", fetch: f.impl });
    const out = await p.runBatch([req("r0"), req("r1")], { sleep: async () => {} });
    expect(out.map((o) => o.text)).toEqual(["first", "second"]);
    expect(f.calls[0]!.body.batch.input_config.requests.requests[0]).toMatchObject({ metadata: { key: "r0" } });
  });

  it("finds inlined responses in either documented location", () => {
    expect(findInlinedResponses({ dest: { inlinedResponses: [{ response: {} }] } })).toHaveLength(1);
    expect(findInlinedResponses({ state: "x" })).toBeUndefined();
  });

  it("fails a batch that ended badly", async () => {
    const f = stubFetch({
      "/models/m:batchGenerateContent": () => ({ name: "batches/1" }),
      "/batches/1": () => ({ metadata: { state: "JOB_STATE_EXPIRED" } }),
    });
    await expect(new GeminiProvider({ apiKey: "k", fetch: f.impl }).runBatch([req("r0")], { sleep: async () => {} })).rejects.toThrow(/EXPIRED/);
  });
});

describe("recordJobs", () => {
  it("runs every prompt 5 times on each pinned model and stores one set per model and option", async () => {
    const records: Record<string, RecordFile> = {};
    const store = memoryRecordStore(records);
    const fx = new FixtureProvider(fixtureOutputs);
    const lines: string[] = [];
    const summary = await recordJobs(pickBetterPromptJobs("pbp_u99_0001", pbp), {
      models: PINNED_MODELS,
      providers: { anthropic: fx, gemini: fx },
      store,
      fixture: true,
      now: fixed,
      log: (l) => lines.push(l),
    });
    expect(summary.recorded).toEqual(["pbp_u99_0001"]);
    const rec = records.pbp_u99_0001!;
    expect(rec.runs).toHaveLength(4);
    expect(rec.runs.every((r) => r.outputs.length === 5 && r.source === "fixture" && r.recordedAt === "2026-12-18T10:00:00Z")).toBe(true);
    expect(rec.runs[0]!.outputs[0]!.usage!.outputTokens).toBeGreaterThan(0);
    expect(lines.some((l) => /output tokens/.test(l))).toBe(true);
  });

  it("uses the Batch API for big jobs and logs real cost", async () => {
    const calls: string[] = [];
    const provider = {
      id: "fake",
      runSync: async () => {
        calls.push("sync");
        return { key: "", text: "", usage: { inputTokens: 0, outputTokens: 0 } };
      },
      runBatch: async (reqs: { key: string }[]) => {
        calls.push(`batch:${reqs.length}`);
        return reqs.map((r) => ({ key: r.key, text: "- a\n- b\n- c", usage: { inputTokens: 1000, outputTokens: 1000 } }));
      },
    };
    const summary = await recordJobs(pickBetterPromptJobs("pbp_u99_0001", pbp), {
      models: [PINNED_MODELS[0]!],
      providers: { anthropic: provider },
      store: memoryRecordStore({}),
      syncBelow: 10,
      now: fixed,
    });
    expect(calls).toEqual(["batch:10"]);
    expect(summary.costs[0]).toMatchObject({ requests: 10, batch: true, inputTokens: 10_000, outputTokens: 10_000 });
    expect(summary.totalCostUSD).toBeCloseTo(10 * runCostUSD(PINNED_MODELS[0]!, { inputTokens: 1000, outputTokens: 1000 }, true));
  });

  it("stores nothing for an item with any failed run", async () => {
    const records: Record<string, RecordFile> = {};
    const fx = new FixtureProvider({ pbp_u99_0001: { "0": ["ok"] } });
    const summary = await recordJobs(pickBetterPromptJobs("pbp_u99_0001", pbp), {
      models: PINNED_MODELS,
      providers: { anthropic: fx, gemini: fx },
      store: memoryRecordStore(records),
      fixture: true,
    });
    expect(summary.recorded).toEqual([]);
    expect(summary.failed[0]!.errors[0]).toMatch(/no fixture output/);
    expect(records).toEqual({});
  });

  it("adds a re-run as a new set and keeps the old one", async () => {
    const records: Record<string, RecordFile> = {};
    const store = memoryRecordStore(records);
    const fx = new FixtureProvider(fixtureOutputs);
    const opts = { models: PINNED_MODELS, providers: { anthropic: fx, gemini: fx }, store, fixture: true };
    await recordJobs(pickBetterPromptJobs("pbp_u99_0001", pbp), { ...opts, now: fixed });
    await recordJobs(pickBetterPromptJobs("pbp_u99_0001", pbp), { ...opts, now: () => new Date("2027-06-01T00:00:00Z") });
    expect(records.pbp_u99_0001!.runs).toHaveLength(8);
    expect(currentRuns(records.pbp_u99_0001!).runs.every((r) => r.recordedAt === "2027-06-01T00:00:00Z")).toBe(true);
    expect(await itemsRecordedOn(store, "gemini-2.5-flash-lite")).toEqual(["pbp_u99_0001"]);
  });
});

describe("currentRuns", () => {
  const out = (text: string) => [{ text }];
  it("keeps the newest set per model and option, and only pinned models", () => {
    const file = appendRuns(
      { exerciseId: "x", recordedAt: "2026-01-01T00:00:00Z", runs: [{ model: "old", option: 0, outputs: out("a") }] },
      "x",
      [{ model: "old", option: 0, outputs: out("b") }, { model: "new", option: 0, outputs: out("c") }],
      "2026-07-01T00:00:00Z",
    );
    expect(file.runs[0]!.recordedAt).toBe("2026-01-01T00:00:00Z");
    expect(currentRuns(file).runs.map((r) => r.outputs[0]!.text)).toEqual(["b", "c"]);
    expect(currentRuns(file, ["new"]).runs.map((r) => r.outputs[0]!.text)).toEqual(["c"]);
  });
});

describe("verification of recorded runs", () => {
  const deps = (records: Record<string, RecordFile>, pinnedModels?: string[]) => ({
    run: async () => printed(""),
    links: offlineLinks(),
    records: memoryRecordStore(records),
    pinnedModels,
  });
  const realRuns = (): RecordFile => ({
    exerciseId: "pbp_u99_0001",
    recordedAt: "2026-12-18T10:00:00Z",
    runs: MODELS.flatMap((model) => [
      { model, option: 0, source: "model" as const, outputs: Array.from({ length: 5 }, () => ({ text: "- a\n- b\n- c" })) },
      { model, option: 1, source: "model" as const, outputs: Array.from({ length: 5 }, () => ({ text: "a paragraph" })) },
    ]),
  });

  it("passes on real runs that meet the thresholds", async () => {
    const { results } = await verifyItemDetailed(pbpItem, deps({ pbp_u99_0001: realRuns() }, MODELS));
    expect(results.find((r) => r.id === "recorded-runs")?.status).toBe("pass");
  });

  it("rejects fixture runs, so dry runs can never publish", async () => {
    const r = realRuns();
    r.runs[0]!.source = "fixture";
    const { results } = await verifyItemDetailed(pbpItem, deps({ pbp_u99_0001: r }, MODELS));
    expect(results.find((x) => x.id === "recorded-runs")?.message).toMatch(/fixture/);
  });

  it("fails when a pinned model has no runs (a replaced model needs a re-run)", async () => {
    const { results } = await verifyItemDetailed(pbpItem, deps({ pbp_u99_0001: realRuns() }, ["claude-haiku-5-5", "gemini-9-flash"]));
    expect(results.find((x) => x.id === "recorded-runs")?.message).toMatch(/gemini-9-flash/);
  });
});

describe("CLI", () => {
  const cli = (...args: string[]) =>
    spawnSync(process.execPath, ["--import", "tsx", path.join("src", "cli.ts"), ...args], {
      cwd: path.resolve(FIXTURES, "..", ".."),
      encoding: "utf8",
      env: { ...process.env, ANTHROPIC_API_KEY: "", GEMINI_API_KEY: "" },
    });

  it("dry run prints the plan and estimated cost without keys or network", () => {
    const r = cli("record", "--path", path.join(FIXTURES, "recorded", "items.json"), "--dry-run");
    expect(r.status).toBe(0);
    expect(r.stdout).toMatch(/2 item\(s\), 3 prompt\(s\), 30 request\(s\)/);
    expect(r.stdout).toMatch(/estimated total \$/);
    expect(r.stdout).toMatch(/Dry run: nothing sent/);
  });

  it("refuses a real run without API keys", () => {
    const r = cli("record", "--path", path.join(FIXTURES, "recorded", "items.json"));
    expect(r.status).toBe(1);
    expect(r.stderr).toMatch(/Missing API key\(s\): ANTHROPIC_API_KEY, GEMINI_API_KEY/);
  });
});
