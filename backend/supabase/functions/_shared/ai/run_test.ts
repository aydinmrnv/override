import { assertEquals, assertRejects } from "jsr:@std/assert@1";
import { ApiError } from "../errors.ts";
import { type AICallRecord, type AIRuntime, runStructured } from "./run.ts";
import { type AIProvider, AIProviderError, type RawResult, type StructuredRequest } from "./types.ts";
import { DEFAULT_PRICES } from "./pricing.ts";
import { PROMPT_DUEL, TEACH_BACK } from "./use-cases.ts";

const USAGE = { inputTokens: 1000, outputTokens: 200, cachedTokens: 0, cacheWriteTokens: 0 };
const CTX = { userId: "6f1c1a2e-3b4d-4c5e-8f90-112233445566", tier: "free" as const };

type Step = RawResult | AIProviderError | "hang";

/** A provider that replays scripted results and records every request. */
class ScriptedProvider implements AIProvider {
  readonly requests: StructuredRequest[] = [];
  constructor(readonly name: string, readonly model: string, private steps: Step[]) {}
  generateStructured(req: StructuredRequest): Promise<RawResult> {
    this.requests.push(req);
    const step = this.steps.shift();
    if (!step) return Promise.reject(new Error("no more scripted steps"));
    if (step === "hang") {
      return new Promise((_, reject) => req.signal?.addEventListener("abort", () => reject(req.signal?.reason)));
    }
    return step instanceof AIProviderError ? Promise.reject(step) : Promise.resolve(step);
  }
}

function runtime(primary: AIProvider, fallback?: AIProvider, timeoutMs = 8000) {
  const logs: AICallRecord[] = [];
  let t = 0;
  const rt: AIRuntime = {
    providers: () => ({ primary, fallback }),
    prices: DEFAULT_PRICES,
    log: (r) => {
      logs.push(r);
      return Promise.resolve();
    },
    timeoutMs,
    now: () => (t += 100),
  };
  return { rt, logs };
}

const ok = (json: unknown): RawResult => ({ json, usage: USAGE });

Deno.test("valid output is returned, validated, costed, and logged once", async () => {
  const primary = new ScriptedProvider("anthropic", "claude-haiku-5-5", [ok({ answer: "Three bullets." })]);
  const { rt, logs } = runtime(primary);
  const out = await runStructured(rt, PROMPT_DUEL, { prompt: "Summarize this in 3 bullets." }, CTX);

  assertEquals(out.data, { answer: "Three bullets." });
  assertEquals(out.provider, "anthropic");
  assertEquals(out.promptVersion, "prompt-duel.v2");
  // 1000 input at $0.10/M + 200 output at $0.50/M = $0.0002
  assertEquals(out.costUSD, 0.0002);
  assertEquals(logs.length, 1);
  assertEquals(logs[0].success, true);
  assertEquals(logs[0].useCase, "prompt_duel");
  assertEquals(logs[0].tier, "free");
  assertEquals(primary.requests[0].maxTokens, 300);
  assertEquals(primary.requests[0].system, PROMPT_DUEL.prompt.system);
});

Deno.test("output that fails the schema is retried once on the same provider", async () => {
  const primary = new ScriptedProvider("anthropic", "claude-haiku-5-5", [
    ok({ answer: "", extra: true }),
    ok({ answer: "Fixed." }),
  ]);
  const fallback = new ScriptedProvider("gemini", "gemini-2.5-flash-lite", []);
  const { rt, logs } = runtime(primary, fallback);
  const out = await runStructured(rt, PROMPT_DUEL, { prompt: "Hi" }, CTX);

  assertEquals(out.data.answer, "Fixed.");
  assertEquals(primary.requests.length, 2);
  assertEquals(fallback.requests.length, 0);
  assertEquals(logs.map((l) => l.success), [false, true]);
  // The failed attempt still cost money and is logged with its cost.
  assertEquals(logs[0].costUSD, 0.0002);
});

Deno.test("two invalid outputs fall back to the other provider", async () => {
  const primary = new ScriptedProvider("anthropic", "claude-haiku-5-5", [ok({ nope: 1 }), ok("not an object")]);
  const fallback = new ScriptedProvider("gemini", "gemini-2.5-flash-lite", [ok({ answer: "From Gemini." })]);
  const { rt, logs } = runtime(primary, fallback);
  const out = await runStructured(rt, PROMPT_DUEL, { prompt: "Hi" }, CTX);

  assertEquals(out.provider, "gemini");
  assertEquals(out.model, "gemini-2.5-flash-lite");
  assertEquals(logs.map((l) => [l.provider, l.success]), [["anthropic", false], ["anthropic", false], [
    "gemini",
    true,
  ]]);
});

Deno.test("a provider error falls back once without retrying the primary", async () => {
  const primary = new ScriptedProvider("anthropic", "claude-haiku-5-5", [new AIProviderError("unavailable", "529")]);
  const fallback = new ScriptedProvider("gemini", "gemini-2.5-flash-lite", [ok({ answer: "Backup." })]);
  const { rt } = runtime(primary, fallback);
  const out = await runStructured(rt, PROMPT_DUEL, { prompt: "Hi" }, CTX);
  assertEquals(out.data.answer, "Backup.");
  assertEquals(primary.requests.length, 1);
});

Deno.test("a slow provider is aborted at the latency limit and the fallback answers", async () => {
  const primary = new ScriptedProvider("anthropic", "claude-haiku-5-5", ["hang"]);
  const fallback = new ScriptedProvider("gemini", "gemini-2.5-flash-lite", [ok({ answer: "Fast." })]);
  const { rt, logs } = runtime(primary, fallback, 20);
  const out = await runStructured(rt, PROMPT_DUEL, { prompt: "Hi" }, CTX);
  assertEquals(out.data.answer, "Fast.");
  assertEquals(primary.requests[0].signal?.aborted, true);
  assertEquals(logs[0].success, false);
});

Deno.test("both providers failing returns AI_UNAVAILABLE", async () => {
  const primary = new ScriptedProvider("anthropic", "claude-haiku-5-5", [new AIProviderError("unavailable", "down")]);
  const fallback = new ScriptedProvider("gemini", "gemini-2.5-flash-lite", [
    new AIProviderError("unavailable", "down"),
  ]);
  const { rt, logs } = runtime(primary, fallback);
  const err = await assertRejects(() => runStructured(rt, PROMPT_DUEL, { prompt: "Hi" }, CTX), ApiError);
  assertEquals(err.code, "AI_UNAVAILABLE");
  assertEquals(logs.length, 2);
});

Deno.test("invalid output everywhere returns AI_INVALID_OUTPUT after three attempts", async () => {
  const primary = new ScriptedProvider("anthropic", "claude-haiku-5-5", [ok({}), ok({})]);
  const fallback = new ScriptedProvider("gemini", "gemini-2.5-flash-lite", [ok({})]);
  const { rt, logs } = runtime(primary, fallback);
  const err = await assertRejects(() => runStructured(rt, PROMPT_DUEL, { prompt: "Hi" }, CTX), ApiError);
  assertEquals(err.code, "AI_INVALID_OUTPUT");
  assertEquals(logs.length, 3);
});

Deno.test("without a fallback provider, invalid output is retried once then fails", async () => {
  const primary = new ScriptedProvider("anthropic", "claude-haiku-5-5", [ok({}), ok({})]);
  const { rt } = runtime(primary);
  const err = await assertRejects(() => runStructured(rt, PROMPT_DUEL, { prompt: "Hi" }, CTX), ApiError);
  assertEquals(err.code, "AI_INVALID_OUTPUT");
  assertEquals(primary.requests.length, 2);
});

Deno.test("a refusal is not retried on another provider", async () => {
  const primary = new ScriptedProvider("anthropic", "claude-haiku-5-5", [new AIProviderError("refused", "no")]);
  const fallback = new ScriptedProvider("gemini", "gemini-2.5-flash-lite", [ok({ answer: "x" })]);
  const { rt } = runtime(primary, fallback);
  const err = await assertRejects(() => runStructured(rt, PROMPT_DUEL, { prompt: "Hi" }, CTX), ApiError);
  assertEquals(err.code, "AI_INVALID_OUTPUT");
  assertEquals(fallback.requests.length, 0);
});

Deno.test("learner text over the input cap is rejected before any provider call", async () => {
  const primary = new ScriptedProvider("anthropic", "claude-haiku-5-5", []);
  const { rt, logs } = runtime(primary);
  const err = await assertRejects(
    () => runStructured(rt, PROMPT_DUEL, { prompt: "x".repeat(401) }, CTX),
    ApiError,
  );
  assertEquals(err.code, "VALIDATION_ERROR");
  assertEquals(primary.requests.length, 0);
  assertEquals(logs.length, 0);

  const err2 = await assertRejects(
    () =>
      runStructured(rt, TEACH_BACK, {
        question: "q",
        reference: "r",
        keyIdeas: [],
        misconceptions: [],
        answer: "y".repeat(301),
      }, CTX),
    ApiError,
  );
  assertEquals(err2.code, "VALIDATION_ERROR");
});

Deno.test("a failing ai_calls insert does not fail the learner's call", async () => {
  const primary = new ScriptedProvider("anthropic", "claude-haiku-5-5", [ok({ answer: "Fine." })]);
  const { rt } = runtime(primary);
  rt.log = () => Promise.reject(new Error("db down"));
  const out = await runStructured(rt, PROMPT_DUEL, { prompt: "Hi" }, CTX);
  assertEquals(out.data.answer, "Fine.");
});
