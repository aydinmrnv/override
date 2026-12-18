import { ApiError, errorResponse } from "../_shared/errors.ts";
import { type FoundingResponse, FoundingResponseSchema } from "../_shared/schemas/founding.ts";

export const FOUNDING_TOTAL = 500;
/** The count is cached for 5 minutes, in this instance and by browsers and CDNs. */
export const CACHE_SECONDS = 300;

export interface FoundingDeps {
  countRemaining(): Promise<number>;
  now?(): number;
}

/** Clamps whatever the database says to 0...500. */
export function toFoundingResponse(remaining: number): FoundingResponse {
  const clamped = Math.min(Math.max(Math.trunc(Number.isFinite(remaining) ? remaining : 0), 0), FOUNDING_TOTAL);
  return { total: FOUNDING_TOTAL, remaining: clamped, live: clamped > 0 };
}

const HEADERS = {
  "Content-Type": "application/json; charset=utf-8",
  "Cache-Control": `public, max-age=${CACHE_SECONDS}`,
  // The website on another origin reads it.
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
};

/** GET /founding-remaining: public, no auth. */
export function createFoundingHandler(deps: FoundingDeps): (req: Request) => Promise<Response> {
  const now = deps.now ?? Date.now;
  let cached: { body: FoundingResponse; at: number } | null = null;

  return async (req: Request): Promise<Response> => {
    try {
      const path = new URL(req.url).pathname.replace(/\/+$/, "");
      if (!path.endsWith("/founding-remaining")) throw new ApiError("NOT_FOUND", "Not found.");
      if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: HEADERS });
      if (req.method !== "GET") throw new ApiError("NOT_FOUND", "Not found.", { method: req.method }, 405);

      if (!cached || now() - cached.at >= CACHE_SECONDS * 1000) {
        const body = FoundingResponseSchema.parse(toFoundingResponse(await deps.countRemaining()));
        cached = { body, at: now() };
      }
      return new Response(JSON.stringify(cached.body), { status: 200, headers: HEADERS });
    } catch (err) {
      const res = errorResponse(err);
      res.headers.set("Access-Control-Allow-Origin", "*");
      return res;
    }
  };
}
