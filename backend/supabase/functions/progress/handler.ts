import { ApiError, errorResponse, jsonResponse } from "../_shared/errors.ts";
import type { AuthUser } from "../_shared/auth.ts";
import {
  MergeGuestRequestSchema,
  type MergeGuestResponse,
  MergeGuestResponseSchema,
  type RestoreResponse,
  RestoreResponseSchema,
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
  /** Reads the learner's completed lessons, streak, XP total, and daily goal. */
  restore(user: AuthUser): Promise<RestoreResponse>;
  /** Resolves the user behind another access token (the guest's), or rejects. */
  userForToken(token: string): Promise<AuthUser>;
  /** Moves the guest's synced progress into the target account (`merge_guest_progress`). */
  mergeGuest(guest: AuthUser, target: AuthUser): Promise<MergeGuestResponse>;
  /** Deletes the guest's auth user once its progress moved. */
  deleteUser(user: AuthUser): Promise<void>;
}

/**
 * `/progress` endpoint group: POST /progress/sync, the only write path for progress, and
 * POST /progress/merge-guest (issue #212). GET /progress reads it back for a new device (#299).
 */
export function createProgressHandler(deps: ProgressDeps): (req: Request) => Promise<Response> {
  return async (req: Request): Promise<Response> => {
    try {
      const path = new URL(req.url).pathname.replace(/\/+$/, "");
      const isSync = path.endsWith("/progress/sync");
      const isMerge = path.endsWith("/progress/merge-guest");
      if (path.endsWith("/progress") && req.method === "GET") {
        const user = await deps.authenticate(req);
        const out = RestoreResponseSchema.safeParse(await deps.restore(user));
        if (!out.success) throw new Error(`GET /progress produced an invalid response: ${out.error.message}`);
        return jsonResponse(out.data);
      }
      if (!isSync && !isMerge) throw new ApiError("NOT_FOUND", "Not found.");
      if (req.method !== "POST") throw new ApiError("NOT_FOUND", "Not found.", { method: req.method }, 405);

      const user = await deps.authenticate(req);
      if (isMerge) return await mergeGuest(deps, user, req);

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

/**
 * POST /progress/merge-guest: the signed-in learner sends the access token of the guest they
 * just left ("Use that progress", S44). The guest must be anonymous and a different user;
 * its synced progress moves to the account, then the guest is deleted.
 */
async function mergeGuest(deps: ProgressDeps, target: AuthUser, req: Request): Promise<Response> {
  if (target.isAnonymous) throw new ApiError("VALIDATION_ERROR", "Sign in before merging a guest.");
  let raw: unknown;
  try {
    raw = JSON.parse(await req.text());
  } catch {
    throw new ApiError("VALIDATION_ERROR", "Body must be JSON.");
  }
  const parsed = MergeGuestRequestSchema.safeParse(raw);
  if (!parsed.success) {
    throw new ApiError("VALIDATION_ERROR", "Invalid request body.", {
      issues: parsed.error.issues.map((i) => i.message),
    });
  }
  let guest: AuthUser;
  try {
    guest = await deps.userForToken(parsed.data.guestAccessToken);
  } catch {
    throw new ApiError("VALIDATION_ERROR", "The guest session is not valid.");
  }
  if (!guest.isAnonymous || guest.id === target.id) {
    throw new ApiError("VALIDATION_ERROR", "Only a guest can be merged into an account.");
  }
  const merged = await deps.mergeGuest(guest, target);
  await deps.deleteUser(guest);
  return jsonResponse(MergeGuestResponseSchema.parse(merged));
}
