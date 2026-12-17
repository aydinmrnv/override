import { ApiError, errorResponse, jsonResponse } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import {
  type SyncRequest,
  SyncRequestSchema,
  type SyncResponse,
  SyncResponseSchema,
} from "../_shared/schemas/progress.ts";

/** Largest request body accepted (200 events fit well under this). */
export const MAX_BODY_BYTES = 128 * 1024;

export interface ProgressDeps {
  authenticate(req: Request): Promise<AuthUser>;
  sync(user: AuthUser, body: SyncRequest): Promise<SyncResponse>;
}

/** `/progress` endpoint group: POST /progress/sync, the only write path for progress. */
export function createProgressHandler(deps: ProgressDeps): (req: Request) => Promise<Response> {
  return async (req: Request): Promise<Response> => {
    try {
      const path = new URL(req.url).pathname.replace(/\/+$/, "");
      if (!path.endsWith("/progress/sync")) throw new ApiError("NOT_FOUND", "Not found.");
      if (req.method !== "POST") throw new ApiError("NOT_FOUND", "Not found.", { method: req.method }, 405);

      const user = await deps.authenticate(req);

      const text = await req.text();
      if (new TextEncoder().encode(text).length > MAX_BODY_BYTES) {
        throw new ApiError("VALIDATION_ERROR", "Request body is too large.");
      }
      let raw: unknown;
      try {
        raw = JSON.parse(text);
      } catch {
        throw new ApiError("VALIDATION_ERROR", "Body must be JSON.");
      }
      const parsed = SyncRequestSchema.safeParse(raw);
      if (!parsed.success) {
        throw new ApiError("VALIDATION_ERROR", "Invalid request body.", {
          issues: parsed.error.issues.map((i) => `${i.path.join(".")}: ${i.message}`),
        });
      }

      const body = await deps.sync(user, parsed.data);
      const out = SyncResponseSchema.safeParse(body);
      if (!out.success) throw new Error(`/progress/sync produced an invalid response: ${out.error.message}`);
      return jsonResponse(out.data);
    } catch (err) {
      return errorResponse(err);
    }
  };
}
