import type { Db } from "../_shared/db.ts";
import type { WebhookResponse } from "../_shared/schemas/revenuecat.ts";
import type { AppliedEvent } from "./handler.ts";

export async function knownUserIds(db: Db, candidates: string[]): Promise<Set<string>> {
  const { data, error } = await db.from("profiles").select("id").in("id", candidates).returns<{ id: string }[]>();
  if (error) throw new Error(error.message);
  return new Set((data ?? []).map((row) => row.id.toLowerCase()));
}

export async function applyEvent(db: Db, event: AppliedEvent): Promise<WebhookResponse["outcome"]> {
  const { data, error } = await db.rpc("apply_revenuecat_event", {
    p_event_id: event.eventId,
    p_type: event.type,
    p_user_id: event.userId,
    p_app_user_id: event.appUserId,
    p_product_id: event.productId,
    p_product_kind: event.productKind,
    p_sparks: event.sparks,
    p_transaction_id: event.transactionId,
    p_original_transaction_id: event.originalTransactionId,
    p_expires_at: event.expiresAt,
    p_environment: event.environment,
    p_cancel_reason: event.cancelReason,
    p_transferred_from: event.transferredFrom,
  });
  if (error) throw new Error(`apply_revenuecat_event failed: ${error.message}`);
  return data as WebhookResponse["outcome"];
}
