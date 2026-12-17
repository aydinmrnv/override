import { assertEquals, assertRejects } from "jsr:@std/assert@1";
import { AnthropicProvider } from "./anthropic.ts";
import { GeminiProvider } from "./gemini.ts";
import { costUSD, DEFAULT_PRICES, loadPrices } from "./pricing.ts";
import { AIProviderError } from "./types.ts";

const SCHEMA = {
  type: "object",
  properties: { answer: { type: "string" } },
  required: ["answer"],
  additionalProperties: false,
};

function fakeFetch(
  status: number,
  body: unknown,
  seen: Array<{ url: string; body: unknown; headers: Headers }>,
): typeof fetch {
  return (input, init) => {
    const req = new Request(input as RequestInfo, init);
    return req.text().then((text) => {
      seen.push({ url: req.url, body: text ? JSON.parse(text) : null, headers: req.headers });
      return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
    });
  };
}

const anthropicMessage = (text: string, stop = "end_turn") => ({
  id: "msg_1",
  type: "message",
  role: "assistant",
  model: "claude-haiku-5-5",
  content: [{ type: "text", text }],
  stop_reason: stop,
  stop_sequence: null,
  usage: { input_tokens: 300, output_tokens: 50, cache_read_input_tokens: 900, cache_creation_input_tokens: 0 },
});

Deno.test("Anthropic request uses structured output, a cached system prompt, and no sampling params", async () => {
  const seen: Array<{ url: string; body: unknown; headers: Headers }> = [];
  const p = new AnthropicProvider({
    apiKey: "test-key",
    model: "claude-haiku-5-5",
    fetch: fakeFetch(200, anthropicMessage('{"answer":"hi"}'), seen),
  });
  const out = await p.generateStructured({ system: "SYS", user: "USER", schema: SCHEMA, maxTokens: 400 });

  assertEquals(out.json, { answer: "hi" });
  assertEquals(out.usage, { inputTokens: 1200, outputTokens: 50, cachedTokens: 900, cacheWriteTokens: 0 });
  const body = seen[0].body as Record<string, unknown>;
  assertEquals(seen[0].url, "https://api.anthropic.com/v1/messages");
  assertEquals(seen[0].headers.get("x-api-key"), "test-key");
  assertEquals(body.model, "claude-haiku-5-5");
  assertEquals(body.max_tokens, 400);
  assertEquals(body.system, [{ type: "text", text: "SYS", cache_control: { type: "ephemeral" } }]);
  assertEquals(body.output_config, { effort: "low", format: { type: "json_schema", schema: SCHEMA } });
  assertEquals("temperature" in body, false);
});

Deno.test("Anthropic failures map to retry kinds", async () => {
  const cases: Array<[number, unknown, string]> = [
    [200, anthropicMessage("not json"), "invalid_output"],
    [200, anthropicMessage('{"answer":', "max_tokens"), "invalid_output"],
    [200, anthropicMessage("", "refusal"), "refused"],
    [529, { type: "error", error: { type: "overloaded_error", message: "busy" } }, "unavailable"],
    [401, { type: "error", error: { type: "authentication_error", message: "bad key" } }, "config"],
  ];
  for (const [status, body, kind] of cases) {
    const p = new AnthropicProvider({ apiKey: "k", model: "claude-haiku-5-5", fetch: fakeFetch(status, body, []) });
    const err = await assertRejects(
      () => p.generateStructured({ system: "S", user: "U", schema: SCHEMA, maxTokens: 10 }),
      AIProviderError,
    );
    assertEquals(err.kind, kind, `HTTP ${status}`);
  }
});

Deno.test("Gemini request asks for JSON with the schema and reports usage", async () => {
  const seen: Array<{ url: string; body: unknown; headers: Headers }> = [];
  const p = new GeminiProvider({
    apiKey: "g-key",
    model: "gemini-2.5-flash-lite",
    fetch: fakeFetch(200, {
      candidates: [{ finishReason: "STOP", content: { parts: [{ text: '{"answer":"yo"}' }] } }],
      usageMetadata: { promptTokenCount: 500, candidatesTokenCount: 20, cachedContentTokenCount: 100 },
    }, seen),
  });
  const out = await p.generateStructured({ system: "SYS", user: "USER", schema: SCHEMA, maxTokens: 300 });
  assertEquals(out.json, { answer: "yo" });
  assertEquals(out.usage, { inputTokens: 500, outputTokens: 20, cachedTokens: 100, cacheWriteTokens: 0 });
  assertEquals(
    seen[0].url,
    "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-lite:generateContent",
  );
  assertEquals(seen[0].headers.get("x-goog-api-key"), "g-key");
  const body = seen[0].body as { generationConfig: Record<string, unknown>; systemInstruction: unknown };
  assertEquals(body.generationConfig, {
    maxOutputTokens: 300,
    responseMimeType: "application/json",
    responseJsonSchema: SCHEMA,
  });
  assertEquals(body.systemInstruction, { parts: [{ text: "SYS" }] });
});

Deno.test("Gemini failures map to retry kinds", async () => {
  const cases: Array<[number, unknown, string]> = [
    [503, {}, "unavailable"],
    [429, {}, "unavailable"],
    [400, {}, "config"],
    [200, { candidates: [{ finishReason: "SAFETY" }] }, "refused"],
    [200, { candidates: [{ finishReason: "STOP", content: { parts: [{ text: "{" }] } }] }, "invalid_output"],
  ];
  for (const [status, body, kind] of cases) {
    const p = new GeminiProvider({ apiKey: "k", model: "m", fetch: fakeFetch(status, body, []) });
    const err = await assertRejects(
      () => p.generateStructured({ system: "S", user: "U", schema: SCHEMA, maxTokens: 10 }),
      AIProviderError,
    );
    assertEquals(err.kind, kind, `HTTP ${status}`);
  }
});

Deno.test("cost uses configured prices, including cache reads and writes", () => {
  const usage = { inputTokens: 1200, outputTokens: 400, cachedTokens: 1000, cacheWriteTokens: 0 };
  // 200 uncached * 0.10 + 1000 cached * 0.01 + 400 out * 0.50 = 230 millionths
  assertEquals(costUSD(DEFAULT_PRICES, "claude-haiku-5-5", usage), 0.00023);
  // A tiny paid call is never logged as free.
  assertEquals(
    costUSD(DEFAULT_PRICES, "claude-haiku-5-5", {
      inputTokens: 1,
      outputTokens: 0,
      cachedTokens: 0,
      cacheWriteTokens: 0,
    }),
    0.000001,
  );
  const prices = loadPrices('{"claude-haiku-5-5":{"inputPerMTok":1,"outputPerMTok":5,"cachedInputPerMTok":0.1}}');
  assertEquals(
    costUSD(prices, "claude-haiku-5-5", { inputTokens: 1000, outputTokens: 0, cachedTokens: 0, cacheWriteTokens: 0 }),
    0.001,
  );
  assertEquals(prices["gemini-2.5-flash-lite"], DEFAULT_PRICES["gemini-2.5-flash-lite"]);
});
