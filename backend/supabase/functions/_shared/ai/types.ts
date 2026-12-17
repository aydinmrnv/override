// Provider-agnostic structured AI calls (docs/06-ai-system.md, Provider abstraction).
// Every live call asks for JSON that matches a schema; nothing free-form reaches the app.

/** A JSON Schema object sent to the provider as the forced output format. */
export type JSONSchema = Record<string, unknown>;

export interface StructuredRequest {
  /** Fixed system prompt. Sent first so providers can cache it. */
  system: string;
  /** The per-request text (learner input plus exercise data). */
  user: string;
  /** Output schema the provider must follow. */
  schema: JSONSchema;
  maxTokens: number;
  /** Abort signal for the latency limit. */
  signal?: AbortSignal;
}

export interface TokenUsage {
  /** All prompt tokens, cached ones included. */
  inputTokens: number;
  outputTokens: number;
  /** Prompt tokens read from cache (billed at the cached rate). */
  cachedTokens: number;
  /** Prompt tokens written to cache (Anthropic only; billed at the cache-write rate). */
  cacheWriteTokens: number;
}

export interface RawResult {
  /** Parsed JSON from the provider, not validated yet. */
  json: unknown;
  usage: TokenUsage;
}

export interface AIProvider {
  readonly name: string;
  readonly model: string;
  generateStructured(req: StructuredRequest): Promise<RawResult>;
}

/**
 * Why a provider call failed.
 * - `unavailable`: network error, timeout, 5xx, rate limit. Fall back to the other provider.
 * - `invalid_output`: the reply was not JSON or did not match the schema. Retry once, then fall back.
 * - `refused`: the model declined. Never retried on another provider.
 * - `config`: missing key or bad request. A bug, not retried.
 */
export type AIFailureKind = "unavailable" | "invalid_output" | "refused" | "config";

export class AIProviderError extends Error {
  readonly kind: AIFailureKind;
  /** Usage spent before the failure, when the provider reported it. */
  readonly usage?: TokenUsage;

  constructor(kind: AIFailureKind, message: string, usage?: TokenUsage) {
    super(message);
    this.name = "AIProviderError";
    this.kind = kind;
    this.usage = usage;
  }
}

export const ZERO_USAGE: TokenUsage = { inputTokens: 0, outputTokens: 0, cachedTokens: 0, cacheWriteTokens: 0 };
