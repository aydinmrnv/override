import { ApiError, errorResponse, jsonResponse } from "../_shared/errors.ts";
import { productFor, type ProductKind } from "../_shared/products.ts";
import {
  type RevenueCatEvent,
  RevenueCatWebhookSchema,
  type WebhookResponse,
  WebhookResponseSchema,
} from "../_shared/schemas/revenuecat.ts";

/** Arguments for `apply_revenuecat_event` (migration 20261218000000_revenuecat_webhook.sql). */
export interface AppliedEvent {
  eventId: string;
  type: string;
  userId: string | null;
  appUserId: string | null;
  productId: string | null;
  productKind: ProductKind | null;
  sparks: number | null;
  transactionId: string | null;
  originalTransactionId: string | null;
  expiresAt: string | null;
  environment: "sandbox" | "production";
  cancelReason: string | null;
  transferredFrom: string[] | null;
}

export interface RevenueCatDeps {
  /** The Authorization value set in the RevenueCat dashboard (REVENUECAT_WEBHOOK_AUTH). */
  secret: string | undefined;
  /** Of these RevenueCat app user ids, the ones that are learners (Supabase user ids). */
  knownUserIds(candidates: string[]): Promise<Set<string>>;
  applyEvent(event: AppliedEvent): Promise<WebhookResponse["outcome"]>;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Constant-time comparison of the Authorization header with the shared secret. */
export async function authorized(header: string | null, secret: string): Promise<boolean> {
  if (!header) return false;
  const value = header.replace(/^Bearer\s+/i, "").trim();
  const encoder = new TextEncoder();
  const [a, b] = await Promise.all([
    crypto.subtle.digest("SHA-256", encoder.encode(value)),
    crypto.subtle.digest("SHA-256", encoder.encode(secret)),
  ]);
  const x = new Uint8Array(a);
  const y = new Uint8Array(b);
  let diff = 0;
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ y[i];
  return diff === 0;
}

/**
 * App user ids to try, best first. The app logs in to RevenueCat with the Supabase user id,
 * so normally `app_user_id` is the learner. A TRANSFER is matched to where it went.
 */
export function candidateUserIds(event: RevenueCatEvent): string[] {
  const ids = event.type === "TRANSFER"
    ? [...(event.transferred_to ?? []), event.app_user_id]
    : [event.app_user_id, event.original_app_user_id, ...(event.aliases ?? [])];
  const seen = new Set<string>();
  for (const id of ids) {
    if (id && UUID.test(id)) seen.add(id.toLowerCase());
  }
  return [...seen];
}

/** Maps a validated RevenueCat event to the SQL function's arguments. */
export function toAppliedEvent(event: RevenueCatEvent, userId: string | null): AppliedEvent {
  const product = productFor(event.product_id);
  const appUserId = event.type === "TRANSFER"
    ? (event.transferred_to?.[0] ?? event.app_user_id ?? null)
    : (event.app_user_id ?? null);
  return {
    eventId: event.id,
    type: event.type,
    userId,
    appUserId,
    productId: event.product_id ?? null,
    productKind: product?.kind ?? null,
    sparks: product?.sparks ?? null,
    transactionId: event.transaction_id ?? null,
    originalTransactionId: event.original_transaction_id ?? event.transaction_id ?? null,
    expiresAt: event.expiration_at_ms ? new Date(event.expiration_at_ms).toISOString() : null,
    // Events without an environment are treated as sandbox, so they never count as sales.
    environment: event.environment === "PRODUCTION" ? "production" : "sandbox",
    cancelReason: event.cancel_reason ?? null,
    transferredFrom: event.type === "TRANSFER" ? (event.transferred_from ?? []) : null,
  };
}

/** POST /revenuecat/webhook (docs/13-backend-api.md, Purchases). */
export function createRevenueCatHandler(deps: RevenueCatDeps): (req: Request) => Promise<Response> {
  return async (req: Request): Promise<Response> => {
    try {
      const path = new URL(req.url).pathname.replace(/\/+$/, "");
      if (!path.endsWith("/revenuecat/webhook")) throw new ApiError("NOT_FOUND", "Not found.");
      if (req.method !== "POST") throw new ApiError("NOT_FOUND", "Not found.", { method: req.method }, 405);

      // Without a configured secret every request is refused, so nobody can post fake purchases.
      if (!deps.secret) throw new Error("REVENUECAT_WEBHOOK_AUTH is not set");
      if (!(await authorized(req.headers.get("Authorization"), deps.secret))) {
        throw new ApiError("UNAUTHORIZED", "Not authorized.");
      }

      const body = RevenueCatWebhookSchema.safeParse(await req.json().catch(() => null));
      if (!body.success) {
        throw new ApiError("VALIDATION_ERROR", "Invalid webhook body.", {
          issues: body.error.issues.map((i) => `${i.path.join(".")}: ${i.message}`),
        });
      }
      const event = body.data.event;

      const candidates = candidateUserIds(event);
      const known = candidates.length > 0 ? await deps.knownUserIds(candidates) : new Set<string>();
      const userId = candidates.find((id) => known.has(id)) ?? null;

      const outcome = await deps.applyEvent(toAppliedEvent(event, userId));
      console.log(JSON.stringify({ level: "info", message: "revenuecat_event", type: event.type, outcome }));

      const parsed = WebhookResponseSchema.safeParse({ received: true, outcome });
      if (!parsed.success) throw new Error(`/revenuecat/webhook produced an invalid response: ${parsed.error.message}`);
      return jsonResponse(parsed.data);
    } catch (err) {
      return errorResponse(err);
    }
  };
}
