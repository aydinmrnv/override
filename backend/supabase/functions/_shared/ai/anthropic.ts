// Anthropic provider: Messages API with structured output (output_config.format = JSON schema).
// The API key comes from the ANTHROPIC_API_KEY secret, never from the app or the repo.

import Anthropic from "npm:@anthropic-ai/sdk@0.137.0";
import { type AIProvider, AIProviderError, type RawResult, type StructuredRequest, type TokenUsage } from "./types.ts";

export interface AnthropicProviderOptions {
  apiKey: string;
  model: string;
  /** Injected in tests. Defaults to the global fetch. */
  fetch?: typeof fetch;
}

export class AnthropicProvider implements AIProvider {
  readonly name = "anthropic";
  readonly model: string;
  readonly #client: Anthropic;

  constructor(opts: AnthropicProviderOptions) {
    this.model = opts.model;
    this.#client = new Anthropic({
      apiKey: opts.apiKey,
      // Retries and fallbacks are decided by runStructured, so the SDK never retries on its own.
      maxRetries: 0,
      ...(opts.fetch ? { fetch: opts.fetch } : {}),
    });
  }

  async generateStructured(req: StructuredRequest): Promise<RawResult> {
    let message: Anthropic.Message;
    try {
      message = await this.#client.messages.create(
        {
          model: this.model,
          max_tokens: req.maxTokens,
          // The system prompt is fixed per prompt version, so it is the cacheable prefix.
          system: [{ type: "text", text: req.system, cache_control: { type: "ephemeral" } }],
          messages: [{ role: "user", content: req.user }],
          // Short, schema-bound answers: no thinking, low effort. Haiku 5.5 rejects
          // non-default sampling parameters, so temperature is not sent.
          thinking: { type: "disabled" },
          output_config: { effort: "low", format: { type: "json_schema", schema: req.schema } },
        },
        { signal: req.signal },
      );
    } catch (err) {
      throw toProviderError(err);
    }

    const usage = toUsage(message.usage);
    if (message.stop_reason === "refusal") {
      throw new AIProviderError("refused", "The model declined the request.", usage);
    }
    if (message.stop_reason === "max_tokens") {
      throw new AIProviderError("invalid_output", "The reply hit max_tokens before the JSON was complete.", usage);
    }
    const text = message.content
      .flatMap((block) => block.type === "text" ? [block.text] : [])
      .join("");
    try {
      return { json: JSON.parse(text), usage };
    } catch {
      throw new AIProviderError("invalid_output", "The reply was not valid JSON.", usage);
    }
  }
}

function toUsage(u: Anthropic.Usage): TokenUsage {
  const cached = u.cache_read_input_tokens ?? 0;
  const written = u.cache_creation_input_tokens ?? 0;
  // `input_tokens` excludes cache reads and writes; ai_calls stores the full prompt size.
  return {
    inputTokens: u.input_tokens + cached + written,
    outputTokens: u.output_tokens,
    cachedTokens: cached,
    cacheWriteTokens: written,
  };
}

function toProviderError(err: unknown): AIProviderError {
  if (err instanceof AIProviderError) return err;
  if (err instanceof Anthropic.AuthenticationError || err instanceof Anthropic.PermissionDeniedError) {
    return new AIProviderError("config", `Anthropic rejected the API key (${err.status}).`);
  }
  if (err instanceof Anthropic.BadRequestError || err instanceof Anthropic.NotFoundError) {
    return new AIProviderError("config", `Anthropic rejected the request (${err.status}): ${err.message}`);
  }
  // Rate limits, overload, 5xx, timeouts, aborts and network errors: try the other provider.
  const message = err instanceof Error ? err.message : String(err);
  return new AIProviderError("unavailable", `Anthropic call failed: ${message}`);
}
