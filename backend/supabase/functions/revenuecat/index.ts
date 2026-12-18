// POST /revenuecat/webhook: RevenueCat events (purchases, renewals, cancellations, refunds).
// Auth is the shared secret RevenueCat sends in the Authorization header, set in the
// RevenueCat dashboard and as the REVENUECAT_WEBHOOK_AUTH Supabase secret.
import { adminClient } from "../_shared/db.ts";
import { createRevenueCatHandler } from "./handler.ts";
import { applyEvent, knownUserIds } from "./load.ts";

Deno.serve(createRevenueCatHandler({
  secret: Deno.env.get("REVENUECAT_WEBHOOK_AUTH"),
  knownUserIds: (candidates) => knownUserIds(adminClient(), candidates),
  applyEvent: (event) => applyEvent(adminClient(), event),
}));
