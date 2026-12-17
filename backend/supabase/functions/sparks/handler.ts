import { ApiError, errorResponse, jsonResponse } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import {
  type ClaimResponse,
  ClaimResponseSchema,
  SparksQuerySchema,
  type SparksResponse,
  SparksResponseSchema,
} from "../_shared/schemas/sparks.ts";

export interface SparksDeps {
  authenticate(req: Request): Promise<AuthUser>;
  loadSparks(user: AuthUser): Promise<SparksResponse>;
  claimAllowance(user: AuthUser): Promise<ClaimResponse>;
}

/** `/sparks` endpoint group: GET /sparks, POST /sparks/claim-daily. */
export function createSparksHandler(deps: SparksDeps): (req: Request) => Promise<Response> {
  return async (req: Request): Promise<Response> => {
    try {
      const url = new URL(req.url);
      const path = url.pathname.replace(/\/+$/, "");
      const route = path.endsWith("/claim-daily") ? "claim" : path.endsWith("/sparks") ? "root" : null;
      if (!route) throw new ApiError("NOT_FOUND", "Not found.");

      const expected = route === "claim" ? "POST" : "GET";
      if (req.method !== expected) {
        throw new ApiError("NOT_FOUND", "Not found.", { method: req.method }, 405);
      }
      const user = await deps.authenticate(req);

      const query = SparksQuerySchema.safeParse(Object.fromEntries(url.searchParams));
      if (!query.success) {
        throw new ApiError("VALIDATION_ERROR", "Unexpected query parameters.", {
          issues: query.error.issues.map((i) => i.message),
        });
      }

      const body = route === "claim" ? await deps.claimAllowance(user) : await deps.loadSparks(user);
      const schema = route === "claim" ? ClaimResponseSchema : SparksResponseSchema;
      const parsed = schema.safeParse(body);
      if (!parsed.success) {
        throw new Error(`/sparks produced an invalid response: ${parsed.error.message}`);
      }
      return jsonResponse(parsed.data);
    } catch (err) {
      return errorResponse(err);
    }
  };
}
