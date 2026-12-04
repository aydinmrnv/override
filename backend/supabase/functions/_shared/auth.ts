import { ApiError } from "./errors.ts";
import type { Db } from "./db.ts";

export interface AuthUser {
  id: string;
  /** True for guest (anonymous) sessions that have not signed in with Apple yet. */
  isAnonymous: boolean;
}

/** Reads the `Authorization: Bearer <jwt>` header or throws UNAUTHORIZED. */
export function bearerToken(req: Request): string {
  const header = req.headers.get("Authorization") ?? "";
  const match = /^Bearer\s+(\S+)$/i.exec(header.trim());
  if (!match) {
    throw new ApiError("UNAUTHORIZED", "Sign in to continue.");
  }
  return match[1];
}

/** Verifies the Supabase JWT with the Auth server and returns the user. */
export async function requireUser(req: Request, db: Db): Promise<AuthUser> {
  const token = bearerToken(req);
  const { data, error } = await db.auth.getUser(token);
  if (error || !data.user) {
    throw new ApiError("UNAUTHORIZED", "Sign in to continue.");
  }
  return { id: data.user.id, isAnonymous: data.user.is_anonymous ?? false };
}
