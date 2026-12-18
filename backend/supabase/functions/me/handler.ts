import { ApiError, errorResponse, jsonResponse } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import {
  DeleteMeBodySchema,
  type DeleteMeResponse,
  DeleteMeResponseSchema,
  MeQuerySchema,
  type MeResponse,
  MeResponseSchema,
  type PatchMeBody,
  PatchMeBodySchema,
} from "../_shared/schemas/me.ts";

export interface MeDeps {
  authenticate(req: Request): Promise<AuthUser>;
  loadMe(user: AuthUser): Promise<MeResponse>;
  /** Writes the given profile fields for this user only. */
  updateProfile(user: AuthUser, patch: PatchMeBody): Promise<void>;
  /** Revokes the Sign in with Apple token for this code. Resolves false on failure or when not configured. */
  revokeApple(authorizationCode: string): Promise<boolean>;
  /** Deletes the RevenueCat customer (same id as the user). Resolves false on failure or when not configured. */
  deleteRevenueCatCustomer(user: AuthUser): Promise<boolean>;
  /** Deletes the auth user. Every learner table cascades from `auth.users`. */
  deleteUser(user: AuthUser): Promise<void>;
}

/** Handles the `/me` endpoint group: GET, PATCH, and DELETE. */
export function createMeHandler(deps: MeDeps): (req: Request) => Promise<Response> {
  return async (req: Request): Promise<Response> => {
    try {
      if (req.method === "GET") return await getMe(deps, req);
      if (req.method === "PATCH") return await patchMe(deps, req);
      if (req.method === "DELETE") return await deleteMe(deps, req);
      throw new ApiError("NOT_FOUND", "Not found.", { method: req.method }, 405);
    } catch (err) {
      return errorResponse(err);
    }
  };
}

async function getMe(deps: MeDeps, req: Request): Promise<Response> {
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
}

/**
 * PATCH /me: updates onboarding answers (AI frequency, AI use), daily goal, timezone, and
 * reminder settings, then returns the same body as GET /me.
 */
async function patchMe(deps: MeDeps, req: Request): Promise<Response> {
  const user = await deps.authenticate(req);
  let raw: unknown;
  try {
    raw = JSON.parse(await req.text());
  } catch {
    throw new ApiError("VALIDATION_ERROR", "Body must be JSON.");
  }
  const parsed = PatchMeBodySchema.safeParse(raw);
  if (!parsed.success) {
    throw new ApiError("VALIDATION_ERROR", "Invalid request body.", {
      issues: parsed.error.issues.map((i) => i.message),
    });
  }
  await deps.updateProfile(user, parsed.data);
  const body = await deps.loadMe(user);
  const checked = MeResponseSchema.safeParse(body);
  if (!checked.success) {
    throw new Error(`PATCH /me produced an invalid response: ${checked.error.message}`);
  }
  return jsonResponse(checked.data);
}

/**
 * DELETE /me: deletes the account and all server data (docs/13-backend-api.md). Purchases
 * and AI call logs keep their rows with `user_id` set to null; everything else cascades.
 */
async function deleteMe(deps: MeDeps, req: Request): Promise<Response> {
  const user = await deps.authenticate(req);

  const text = await req.text();
  let raw: unknown = {};
  if (text.trim().length > 0) {
    try {
      raw = JSON.parse(text);
    } catch {
      throw new ApiError("VALIDATION_ERROR", "Body must be JSON.");
    }
  }
  const parsedBody = DeleteMeBodySchema.safeParse(raw);
  if (!parsedBody.success) {
    throw new ApiError("VALIDATION_ERROR", "Invalid request body.", {
      issues: parsedBody.error.issues.map((i) => i.message),
    });
  }

  // Revoke first, while the account still exists. A failed revoke never blocks deletion.
  const code = parsedBody.data.appleAuthorizationCode;
  const appleTokenRevoked = code && !user.isAnonymous ? await deps.revokeApple(code) : false;

  // Same rule for RevenueCat: a failure is logged and never blocks deletion.
  const revenueCatDeleted = await deps.deleteRevenueCatCustomer(user);
  if (!revenueCatDeleted) {
    console.error(JSON.stringify({ level: "warn", message: "revenuecat_customer_not_deleted" }));
  }

  await deps.deleteUser(user);

  const body: DeleteMeResponse = { deleted: true, appleTokenRevoked };
  return jsonResponse(DeleteMeResponseSchema.parse(body));
}
