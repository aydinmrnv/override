import { z } from "npm:zod@3.25.76";

// RevenueCat webhook body (https://www.revenuecat.com/docs/integrations/webhooks/event-types-and-fields).
// Unlike our own API, unknown fields are allowed: RevenueCat adds fields over time and a
// rejected event would be retried forever. Only the fields below are read.

const optionalString = z.string().nullish();
const optionalMs = z.number().int().nonnegative().nullish();

export const RevenueCatEventSchema = z.object({
  id: z.string().min(1).max(200),
  type: z.string().min(1).max(64),
  app_user_id: optionalString,
  original_app_user_id: optionalString,
  aliases: z.array(z.string()).nullish(),
  transferred_from: z.array(z.string()).nullish(),
  transferred_to: z.array(z.string()).nullish(),
  product_id: optionalString,
  transaction_id: optionalString,
  original_transaction_id: optionalString,
  expiration_at_ms: optionalMs,
  environment: z.enum(["SANDBOX", "PRODUCTION"]).nullish(),
  cancel_reason: optionalString,
});
export type RevenueCatEvent = z.infer<typeof RevenueCatEventSchema>;

export const RevenueCatWebhookSchema = z.object({
  api_version: z.string().nullish(),
  event: RevenueCatEventSchema,
});

export const WebhookResponseSchema = z.object({
  received: z.literal(true),
  outcome: z.enum(["applied", "ignored", "unmatched", "duplicate"]),
}).strict();
export type WebhookResponse = z.infer<typeof WebhookResponseSchema>;
