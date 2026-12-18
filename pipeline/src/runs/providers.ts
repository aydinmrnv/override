// Model providers for recorded runs. Raw REST (no SDKs): each provider is a few POSTs, and the
// backend calls the same APIs the same way (backend/supabase/functions/_shared/ai/).
// Keys come from the environment only (ANTHROPIC_API_KEY, GEMINI_API_KEY) and are never logged.
//
// Batch APIs are 50% off but take minutes to hours, so small jobs use the sync endpoints instead
// (see `syncBelow` in runner.ts).
import type { Usage } from "./models.ts";
import type { PromptSpec } from "./prompts.ts";

export interface RunRequest {
  /** Unique within one call; matches the result back to its request. Letters, digits, _ and - only. */
  key: string;
  model: string;
  prompt: PromptSpec;
  maxTokens: number;
  /** Which item, option, and run this request is. Providers don't send it; fixtures use it. */
  tag?: { exerciseId: string; option: string; runIndex: number };
}

export interface RunResult {
  key: string;
  text?: string;
  error?: string;
  usage: Usage;
}

export interface BatchOptions {
  pollMs?: number;
  /** Gives up after this long. Both providers allow up to 24 hours or more; default 26 hours. */
  timeoutMs?: number;
  log?: (line: string) => void;
  sleep?: (ms: number) => Promise<void>;
}

export interface Provider {
  readonly id: string;
  runSync(req: RunRequest): Promise<RunResult>;
  runBatch(reqs: RunRequest[], opts?: BatchOptions): Promise<RunResult[]>;
}

type Fetch = typeof fetch;
const ZERO: Usage = { inputTokens: 0, outputTokens: 0 };
const defaultSleep = (ms: number) => new Promise<void>((r) => setTimeout(r, ms));

async function json(res: Response, what: string): Promise<unknown> {
  if (!res.ok) {
    const body = await res.text().catch(() => "");
    throw new Error(`${what}: HTTP ${res.status} ${body.slice(0, 300)}`);
  }
  return res.json();
}

async function poll<T>(check: () => Promise<T | undefined>, opts: BatchOptions, label: string): Promise<T> {
  const sleep = opts.sleep ?? defaultSleep;
  const pollMs = opts.pollMs ?? 30_000;
  const deadline = Date.now() + (opts.timeoutMs ?? 26 * 3600_000);
  for (;;) {
    const done = await check();
    if (done !== undefined) return done;
    if (Date.now() > deadline) throw new Error(`${label} did not finish in time`);
    await sleep(pollMs);
  }
}

// ---------------------------------------------------------------------------
// Anthropic: Messages API and Message Batches API
// ---------------------------------------------------------------------------

interface AnthropicMessage {
  content?: Array<{ type: string; text?: string }>;
  usage?: { input_tokens?: number; output_tokens?: number };
  stop_reason?: string;
}

const anthropicUsage = (m: AnthropicMessage): Usage => ({
  inputTokens: m.usage?.input_tokens ?? 0,
  outputTokens: m.usage?.output_tokens ?? 0,
});
const anthropicText = (m: AnthropicMessage) => (m.content ?? []).filter((b) => b.type === "text").map((b) => b.text ?? "").join("");

export class AnthropicProvider implements Provider {
  readonly id = "anthropic";
  readonly #key: string;
  readonly #fetch: Fetch;
  readonly #base: string;

  constructor(opts: { apiKey: string; fetch?: Fetch; baseUrl?: string }) {
    this.#key = opts.apiKey;
    this.#fetch = opts.fetch ?? fetch;
    this.#base = opts.baseUrl ?? "https://api.anthropic.com";
  }

  #headers() {
    return { "x-api-key": this.#key, "anthropic-version": "2023-06-01", "content-type": "application/json" };
  }

  #params(req: RunRequest) {
    // Default temperature (decided 2026-12-17), so `temperature` is left out. With a JSON schema the
    // request matches the backend's live call (_shared/ai/anthropic.ts): forced format, no thinking.
    return {
      model: req.model,
      max_tokens: req.maxTokens,
      ...(req.prompt.system ? { system: req.prompt.system } : {}),
      messages: req.prompt.messages,
      ...(req.prompt.jsonSchema
        ? { thinking: { type: "disabled" }, output_config: { effort: "low", format: { type: "json_schema", schema: req.prompt.jsonSchema } } }
        : {}),
    };
  }

  async runSync(req: RunRequest): Promise<RunResult> {
    try {
      const res = await this.#fetch(`${this.#base}/v1/messages`, { method: "POST", headers: this.#headers(), body: JSON.stringify(this.#params(req)) });
      const m = (await json(res, "Anthropic messages")) as AnthropicMessage;
      return { key: req.key, text: anthropicText(m), usage: anthropicUsage(m) };
    } catch (e) {
      return { key: req.key, error: e instanceof Error ? e.message : String(e), usage: ZERO };
    }
  }

  async runBatch(reqs: RunRequest[], opts: BatchOptions = {}): Promise<RunResult[]> {
    const created = (await json(
      await this.#fetch(`${this.#base}/v1/messages/batches`, {
        method: "POST",
        headers: this.#headers(),
        body: JSON.stringify({ requests: reqs.map((r) => ({ custom_id: r.key, params: this.#params(r) })) }),
      }),
      "Anthropic create batch",
    )) as { id: string };
    opts.log?.(`anthropic batch ${created.id}: ${reqs.length} requests sent`);

    const resultsUrl = await poll(
      async () => {
        const b = (await json(await this.#fetch(`${this.#base}/v1/messages/batches/${created.id}`, { headers: this.#headers() }), "Anthropic batch status")) as {
          processing_status: string;
          results_url?: string | null;
        };
        return b.processing_status === "ended" ? (b.results_url ?? `${this.#base}/v1/messages/batches/${created.id}/results`) : undefined;
      },
      opts,
      `Anthropic batch ${created.id}`,
    );

    const res = await this.#fetch(resultsUrl, { headers: this.#headers() });
    if (!res.ok) throw new Error(`Anthropic batch results: HTTP ${res.status}`);
    const byKey = new Map<string, RunResult>();
    for (const line of (await res.text()).split("\n")) {
      if (!line.trim()) continue;
      const row = JSON.parse(line) as { custom_id: string; result: { type: string; message?: AnthropicMessage; error?: unknown } };
      if (row.result.type === "succeeded" && row.result.message) {
        byKey.set(row.custom_id, { key: row.custom_id, text: anthropicText(row.result.message), usage: anthropicUsage(row.result.message) });
      } else {
        byKey.set(row.custom_id, { key: row.custom_id, error: `batch result ${row.result.type}: ${JSON.stringify(row.result.error ?? {}).slice(0, 200)}`, usage: ZERO });
      }
    }
    return reqs.map((r) => byKey.get(r.key) ?? { key: r.key, error: "missing from batch results", usage: ZERO });
  }
}

// ---------------------------------------------------------------------------
// Gemini: generateContent and Batch Mode (inline requests)
// ---------------------------------------------------------------------------

interface GeminiResponse {
  candidates?: Array<{ finishReason?: string; content?: { parts?: Array<{ text?: string; thought?: boolean }> } }>;
  promptFeedback?: { blockReason?: string };
  usageMetadata?: { promptTokenCount?: number; candidatesTokenCount?: number; thoughtsTokenCount?: number };
}

const geminiUsage = (r: GeminiResponse): Usage => ({
  inputTokens: r.usageMetadata?.promptTokenCount ?? 0,
  // Thinking tokens are billed as output.
  outputTokens: (r.usageMetadata?.candidatesTokenCount ?? 0) + (r.usageMetadata?.thoughtsTokenCount ?? 0),
});

function geminiResult(key: string, r: GeminiResponse): RunResult {
  const usage = geminiUsage(r);
  if (r.promptFeedback?.blockReason) return { key, error: `blocked: ${r.promptFeedback.blockReason}`, usage };
  const parts = r.candidates?.[0]?.content?.parts ?? [];
  return { key, text: parts.filter((p) => !p.thought).map((p) => p.text ?? "").join(""), usage };
}

/** Finds the inlined responses in a finished batch. The REST docs show more than one location, so check each. */
export function findInlinedResponses(batch: unknown): Array<{ response?: GeminiResponse; error?: unknown; metadata?: { key?: string } }> | undefined {
  const b = batch as Record<string, any>;
  const candidates = [
    b?.response?.inlinedResponses,
    b?.dest?.inlinedResponses,
    b?.output?.inlinedResponses,
    b?.metadata?.output?.inlinedResponses,
    b?.response?.output?.inlinedResponses,
  ];
  for (const c of candidates) {
    if (Array.isArray(c)) return c;
    if (Array.isArray(c?.inlinedResponses)) return c.inlinedResponses;
  }
  return undefined;
}

function geminiState(batch: unknown): string | undefined {
  const b = batch as Record<string, any>;
  return b?.state ?? b?.metadata?.state ?? b?.response?.state ?? (b?.done ? "JOB_STATE_SUCCEEDED" : undefined);
}

export class GeminiProvider implements Provider {
  readonly id = "gemini";
  readonly #key: string;
  readonly #fetch: Fetch;
  readonly #base: string;

  constructor(opts: { apiKey: string; fetch?: Fetch; baseUrl?: string }) {
    this.#key = opts.apiKey;
    this.#fetch = opts.fetch ?? fetch;
    this.#base = opts.baseUrl ?? "https://generativelanguage.googleapis.com/v1beta";
  }

  #headers() {
    return { "x-goog-api-key": this.#key, "content-type": "application/json" };
  }

  #body(req: RunRequest) {
    return {
      ...(req.prompt.system ? { systemInstruction: { parts: [{ text: req.prompt.system }] } } : {}),
      contents: req.prompt.messages.map((m) => ({ role: m.role === "assistant" ? "model" : "user", parts: [{ text: m.content }] })),
      generationConfig: {
        maxOutputTokens: req.maxTokens,
        // Same structured output as the backend's live call (_shared/ai/gemini.ts).
        ...(req.prompt.jsonSchema ? { responseMimeType: "application/json", responseJsonSchema: req.prompt.jsonSchema } : {}),
      },
    };
  }

  async runSync(req: RunRequest): Promise<RunResult> {
    try {
      const res = await this.#fetch(`${this.#base}/models/${encodeURIComponent(req.model)}:generateContent`, {
        method: "POST",
        headers: this.#headers(),
        body: JSON.stringify(this.#body(req)),
      });
      return geminiResult(req.key, (await json(res, "Gemini generateContent")) as GeminiResponse);
    } catch (e) {
      return { key: req.key, error: e instanceof Error ? e.message : String(e), usage: ZERO };
    }
  }

  async runBatch(reqs: RunRequest[], opts: BatchOptions = {}): Promise<RunResult[]> {
    const models = [...new Set(reqs.map((r) => r.model))];
    if (models.length !== 1) throw new Error("a Gemini batch runs one model; split requests by model");
    const created = (await json(
      await this.#fetch(`${this.#base}/models/${encodeURIComponent(models[0]!)}:batchGenerateContent`, {
        method: "POST",
        headers: this.#headers(),
        body: JSON.stringify({
          batch: {
            display_name: `recorded-runs-${Date.now()}`,
            input_config: { requests: { requests: reqs.map((r) => ({ request: this.#body(r), metadata: { key: r.key } })) } },
          },
        }),
      }),
      "Gemini create batch",
    )) as { name: string };
    opts.log?.(`gemini batch ${created.name}: ${reqs.length} requests sent`);

    const finished = await poll(
      async () => {
        const b = await json(await this.#fetch(`${this.#base}/${created.name}`, { headers: this.#headers() }), "Gemini batch status");
        const state = geminiState(b);
        if (state === "JOB_STATE_SUCCEEDED" || state === "BATCH_STATE_SUCCEEDED") return b;
        if (state && /FAILED|CANCELLED|EXPIRED/.test(state)) throw new Error(`Gemini batch ${created.name} ended as ${state}`);
        return undefined;
      },
      opts,
      `Gemini batch ${created.name}`,
    );

    const rows = findInlinedResponses(finished);
    if (!rows) throw new Error(`Gemini batch ${created.name} finished without inlined responses`);
    return reqs.map((req, i) => {
      // Match by metadata key; fall back to position, which the API keeps for inline requests.
      const row = rows.find((r) => r.metadata?.key === req.key) ?? rows[i];
      if (!row) return { key: req.key, error: "missing from batch results", usage: ZERO };
      if (row.error || !row.response) return { key: req.key, error: `batch error: ${JSON.stringify(row.error ?? {}).slice(0, 200)}`, usage: ZERO };
      return geminiResult(req.key, row.response);
    });
  }
}

// ---------------------------------------------------------------------------
// Fixtures: canned outputs for dry runs and tests (no network, no keys)
// ---------------------------------------------------------------------------

/**
 * Fixture file shape: `{ "<exerciseId>": { "<option>": ["output 1", "output 2", ...] } }`.
 * Run i of a prompt gets output i (cycling), on every model. Usage is estimated from length.
 */
export type FixtureOutputs = Record<string, Record<string, string[]>>;

export const estimateTokens = (text: string) => Math.ceil(text.length / 4);

export class FixtureProvider implements Provider {
  readonly id = "fixture";
  readonly #outputs: FixtureOutputs;

  constructor(outputs: FixtureOutputs) {
    this.#outputs = outputs;
  }

  async runSync(req: RunRequest): Promise<RunResult> {
    const where = req.tag;
    const list = where ? this.#outputs[where.exerciseId]?.[where.option] : undefined;
    const inputTokens = estimateTokens((req.prompt.system ?? "") + req.prompt.messages.map((m) => m.content).join(""));
    if (!where || !list?.length) return { key: req.key, error: `no fixture output for ${where?.exerciseId ?? req.key} option ${where?.option ?? "?"}`, usage: ZERO };
    const out = list[where.runIndex % list.length]!;
    // Fixture files hold plain answers; wrap them the way a forced JSON answer comes back.
    const text = req.prompt.answerField ? JSON.stringify({ [req.prompt.answerField]: out }) : out;
    return { key: req.key, text, usage: { inputTokens, outputTokens: estimateTokens(out) } };
  }

  async runBatch(reqs: RunRequest[]): Promise<RunResult[]> {
    return Promise.all(reqs.map((r) => this.runSync(r)));
  }
}
