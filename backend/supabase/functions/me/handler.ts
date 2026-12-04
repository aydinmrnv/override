import { ApiError, errorResponse, jsonResponse } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import {
  type MePatch,
  MePatchSchema,
  MeQuerySchema,
  type MeResponse,
  MeResponseSchema,
} from "../_shared/schemas/me.ts";

export interface MeDeps {
  authenticate(req: Request): Promise<AuthUser>;
  loadMe(user: AuthUser): Promise<MeResponse>;
  /** Writes the validated body to the caller's own profile row. */
  updateMe(user: AuthUser, patch: MePatch): Promise<void>;
}

/** The PATCH body is small (a few enums); anything bigger is rejected before parsing. */
export const MAX_PATCH_BYTES = 4096;

function validationError(message: string, issues: { message: string; path: (string | number)[] }[] = []): ApiError {
  return new ApiError("VALIDATION_ERROR", message, {
    issues: issues.map((i) => ({ path: i.path.join("."), message: i.message })),
  });
}

async function readPatch(req: Request): Promise<MePatch> {
  const text = await req.text();
  if (new TextEncoder().encode(text).length > MAX_PATCH_BYTES) {
    throw validationError("Request body is too large.");
  }
  let json: unknown;
  try {
    json = JSON.parse(text);
  } catch {
    throw validationError("Request body must be JSON.");
  }
  const parsed = MePatchSchema.safeParse(json);
  if (!parsed.success) {
    throw validationError("Invalid profile update.", parsed.error.issues);
  }
  return parsed.data;
}

/** Handles the `/me` endpoint group: GET and PATCH (DELETE comes later). */
export function createMeHandler(deps: MeDeps): (req: Request) => Promise<Response> {
  async function respondWithMe(user: AuthUser): Promise<Response> {
    const body = await deps.loadMe(user);
    // Never send a shape the app does not expect.
    const parsed = MeResponseSchema.safeParse(body);
    if (!parsed.success) {
      throw new Error(`/me produced an invalid response: ${parsed.error.message}`);
    }
    return jsonResponse(parsed.data);
  }

  return async (req: Request): Promise<Response> => {
    try {
      if (req.method !== "GET" && req.method !== "PATCH") {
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

      if (req.method === "PATCH") {
        const patch = await readPatch(req);
        await deps.updateMe(user, patch);
      }
      return await respondWithMe(user);
    } catch (err) {
      return errorResponse(err);
    }
  };
}
