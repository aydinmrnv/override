# RevenueCat webhook choices

Issue #35. Docs were silent on these, so the simplest option was picked:

- **Spark pack refunds debit the whole pack**, even if some was spent. The balance can go below zero, which blocks spending until it is positive again. Alternative: debit only what is left.
- **Monthly paid Sparks are granted by `POST /sparks/claim-daily`**, not by the webhook (13-backend-api.md said the webhook "credits monthly grants"). The claim already tops up once per local month for any paid learner, lifetime included, so a renewal needs no extra grant.
- **Unmatched purchases** (an app user id that is not a Supabase user id, for example a purchase before the app logged in to RevenueCat) are stored without a user and give nothing until a `TRANSFER` moves them.
- **`PRODUCT_CHANGE` is recorded only.** The new product arrives as a `RENEWAL`.
- **Sandbox events are applied** (so TestFlight purchases work end to end) and logged with `environment = sandbox`. Founding spots count production purchases only.

Confirm or change. Each is a small change in `apply_revenuecat_event` (migration `20261218000000_revenuecat_webhook.sql`).
