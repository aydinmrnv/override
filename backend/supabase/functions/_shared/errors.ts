// Standard error format for every endpoint (docs/13-backend-api.md):
// { "error": { "code": "OUT_OF_SPARKS", "message": "Not enough Sparks.", "details": {} } }

export const ERROR_CODES = [
  "UNAUTHORIZED",
  "VALIDATION_ERROR",
  "OUT_OF_SPARKS",
  "RATE_LIMITED",
  "DAILY_CAP_REACHED",
  "AI_UNAVAILABLE",
  "AI_INVALID_OUTPUT",
  "NOT_ENTITLED",
  "NOT_FOUND",
  "INTERNAL",
] as const;

export type ErrorCode = typeof ERROR_CODES[number];

const STATUS: Record<ErrorCode, number> = {
  UNAUTHORIZED: 401,
  VALIDATION_ERROR: 400,
  OUT_OF_SPARKS: 402,
  RATE_LIMITED: 429,
  DAILY_CAP_REACHED: 429,
  AI_UNAVAILABLE: 503,
  AI_INVALID_OUTPUT: 502,
  NOT_ENTITLED: 403,
  NOT_FOUND: 404,
  INTERNAL: 500,
};

export class ApiError extends Error {
  readonly code: ErrorCode;
  readonly details: Record<string, unknown>;
  readonly status: number;

  constructor(
    code: ErrorCode,
    message: string,
    details: Record<string, unknown> = {},
    status: number = STATUS[code],
  ) {
    super(message);
    this.name = "ApiError";
    this.code = code;
    this.details = details;
    this.status = status;
  }
}

export function statusFor(code: ErrorCode): number {
  return STATUS[code];
}

const JSON_HEADERS = { "Content-Type": "application/json; charset=utf-8" };

export function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: JSON_HEADERS });
}

/** Turns any thrown value into the standard error response. Unknown errors become INTERNAL. */
export function errorResponse(err: unknown): Response {
  const apiError = err instanceof ApiError ? err : new ApiError("INTERNAL", "Something went wrong.");
  if (!(err instanceof ApiError)) {
    // Structured log without request bodies or prompt text.
    console.error(JSON.stringify({
      level: "error",
      message: err instanceof Error ? err.message : String(err),
    }));
  }
  return jsonResponse(
    {
      error: {
        code: apiError.code,
        message: apiError.message,
        details: apiError.details,
      },
    },
    apiError.status,
  );
}
