import { ApiError, errorResponse, jsonResponse } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import { MeQuerySchema, type MeResponse, MeResponseSchema } from "../_shared/schemas/me.ts";

export interface MeDeps {
  authenticate(req: Request): Promise<AuthUser>;
  loadMe(user: AuthUser): Promise<MeResponse>;
}

/** Handles the `/me` endpoint group. Only GET exists so far (PATCH and DELETE come later). */
export function createMeHandler(deps: MeDeps): (req: Request) => Promise<Response> {
  return async (req: Request): Promise<Response> => {
    try {
      if (req.method !== "GET") {
        throw new ApiError("NOT_FOUND", "Not found.", { method: req.method }, 405);
      }
      const user = await deps.authenticate(req);

      const query = Object.fromEntries(new URL(req.url).searchParams);
      const parsedQuery = MeQuerySchema.safeParse(query);
      if (!parsedQuery.success) {
        throw new ApiError("VALIDATION_ERROR", "Unexpected query parameters.", {
          issues: parsedQuery.error.issues.map((i) => i.message),
        });
      }

      const body = await deps.loadMe(user);
      // Never send a shape the app does not expect.
      const parsed = MeResponseSchema.safeParse(body);
      if (!parsed.success) {
        throw new Error(`GET /me produced an invalid response: ${parsed.error.message}`);
      }
      return jsonResponse(parsed.data);
    } catch (err) {
      return errorResponse(err);
    }
  };
}
