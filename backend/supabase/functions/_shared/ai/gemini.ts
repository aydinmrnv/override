// Gemini provider, the fallback (docs/00-decisions.md: fallback provider supported, for example Gemini).
// Raw REST because the call is one POST; the key comes from the GEMINI_API_KEY secret.

import { type AIProvider, AIProviderError, type RawResult, type StructuredRequest, type TokenUsage } from "./types.ts";

export interface GeminiProviderOptions {
  apiKey: string;
  model: string;
  fetch?: typeof fetch;
  baseUrl?: string;
}

interface GeminiResponse {
  candidates?: Array<{ finishReason?: string; content?: { parts?: Array<{ text?: string }> } }>;
  promptFeedback?: { blockReason?: string };
  usageMetadata?: {
    promptTokenCount?: number;
    candidatesTokenCount?: number;
    cachedContentTokenCount?: number;
    thoughtsTokenCount?: number;
  };
}

export class GeminiProvider implements AIProvider {
  readonly name = "gemini";
  readonly model: string;
  readonly #apiKey: string;
  readonly #fetch: typeof fetch;
  readonly #baseUrl: string;

  constructor(opts: GeminiProviderOptions) {
    this.model = opts.model;
    this.#apiKey = opts.apiKey;
    this.#fetch = opts.fetch ?? fetch;
    this.#baseUrl = opts.baseUrl ?? "https://generativelanguage.googleapis.com/v1beta";
  }

  async generateStructured(req: StructuredRequest): Promise<RawResult> {
    let res: Response;
    try {
      res = await this.#fetch(`${this.#baseUrl}/models/${encodeURIComponent(this.model)}:generateContent`, {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": this.#apiKey },
        body: JSON.stringify({
          systemInstruction: { parts: [{ text: req.system }] },
          contents: [{ role: "user", parts: [{ text: req.user }] }],
          generationConfig: {
            maxOutputTokens: req.maxTokens,
            responseMimeType: "application/json",
            responseJsonSchema: req.schema,
          },
        }),
        signal: req.signal,
      });
    } catch (err) {
      throw new AIProviderError("unavailable", `Gemini call failed: ${err instanceof Error ? err.message : err}`);
    }

    if (!res.ok) {
      await res.body?.cancel();
      const kind = res.status === 429 || res.status >= 500 ? "unavailable" : "config";
      throw new AIProviderError(kind, `Gemini returned HTTP ${res.status}.`);
    }

    const body = await res.json() as GeminiResponse;
    const usage = toUsage(body);
    const candidate = body.candidates?.[0];
    if (body.promptFeedback?.blockReason || candidate?.finishReason === "SAFETY") {
      throw new AIProviderError("refused", "The model declined the request.", usage);
    }
    if (candidate?.finishReason === "MAX_TOKENS") {
      throw new AIProviderError("invalid_output", "The reply hit max_tokens before the JSON was complete.", usage);
    }
    const text = (candidate?.content?.parts ?? []).map((p) => p.text ?? "").join("");
    try {
      return { json: JSON.parse(text), usage };
    } catch {
      throw new AIProviderError("invalid_output", "The reply was not valid JSON.", usage);
    }
  }
}

function toUsage(body: GeminiResponse): TokenUsage {
  const m = body.usageMetadata ?? {};
  return {
    inputTokens: m.promptTokenCount ?? 0,
    // Thinking tokens are billed as output.
    outputTokens: (m.candidatesTokenCount ?? 0) + (m.thoughtsTokenCount ?? 0),
    cachedTokens: m.cachedContentTokenCount ?? 0,
    cacheWriteTokens: 0,
  };
}
