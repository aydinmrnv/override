# Architecture

## System diagram

```
┌──────────────────────────┐        HTTPS (JWT)        ┌───────────────────────────────┐
│ iOS app (SwiftUI)        │ ────────────────────────► │ Supabase Edge Functions (TS)  │
│ - Lessons, exercises     │                           │ - /ai/* (Prompt Duel, Build,  │
│ - SwiftData cache        │ ◄──────────────────────── │   Teach It Back, fallback)    │
│ - RevenueCat SDK         │                           │ - /sparks, /progress, /daily  │
│ - Foundation Models      │                           │ - /revenuecat/webhook         │
│ - WidgetKit, ActivityKit │                           └──────────────┬────────────────┘
│ - WKWebView (builds)     │                                          │
└───────────┬──────────────┘                                          ▼
            │ download packs                              ┌───────────────────────────┐
            ▼                                             │ Postgres (RLS)            │
┌──────────────────────────┐                              │ users, progress, ledger,  │
│ Supabase Storage         │                              │ ai_calls, purchases, ...  │
│ content packs (JSON.gz)  │                              └───────────────────────────┘
└───────────▲──────────────┘                                          ▲
            │ publish                                                 │ App Store Server
┌───────────┴──────────────┐                              ┌───────────┴───────────────┐
│ Pipeline (server, TS CLI)│ ── Batch API ──► AI provider │ App Store Server          │
│ generate/verify/publish  │                              │ RevenueCat → webhook      │
│ Docker sandbox, Playwright│                             └───────────────────────────┘
└──────────────────────────┘
                                   AI providers: Anthropic (primary), Gemini (fallback)
```

## Components

### iOS app
- SwiftUI, Swift 6 strict concurrency, minimum iOS 26.
- Local-first: lessons and progress work offline from cached packs and SwiftData. Sync to backend when online.
- Details in `10-ios-app.md`.

### Backend (Supabase)
- **Auth:** Sign in with Apple (primary). Anonymous sessions allowed for guests, upgraded on sign-in.
- **Postgres:** user data, progress, Spark ledger, purchases, AI call logs, Daily Bug, leagues. RLS on all tables.
- **Edge Functions (TypeScript/Deno):** AI proxy, Spark gate, IAP verification, Daily Bug, sync endpoints.
- **Storage:** content packs bucket (public read).
- **Cron (pg_cron or scheduled functions):** daily grants reset logic, Daily Bug rotation, league rollover, cost alerts.

Why Supabase: one vendor for auth, database, storage, and functions; generous free tier; Postgres with RLS; TypeScript functions. Swappable later because the app only talks to Override's own endpoints.

### Pipeline
- TypeScript CLI. Runs on the owner's server (Dell R720xd) for batch generation and verification, and on the owner's Mac during development. Uses provider Batch APIs, Docker for sandboxed execution, Playwright + axe-core for web checks.
- The review tool runs on the server as a small web app behind Cloudflare Access (owner only).

### Owner's server (Dell R720xd, hybrid hosting)
Decided 2026-12-03. Reached through a Cloudflare Tunnel (no open router ports, home IP hidden). Runs everything that is **not** on the app's critical path:
- Website: landing page, waitlist, `/privacy`, `/terms`, `/support`, founding spots counter (reads `/founding-remaining`).
- Waitlist storage (small API + Postgres or SQLite on the server).
- Content pipeline, review tool, Docker sandboxes (JS, Python, Git, web).
- Nightly backups of the Supabase database (`pg_dump`, kept 30 days, restore tested monthly).

Supabase cloud runs everything the app needs to be online: auth, database, Edge Functions, content pack storage. If the home server or home internet is down, the app keeps working. Details in `17-operations.md`.
- Shares JSON schemas with backend and (mirrored) iOS models.

## Shared schemas

- Source of truth: `backend/supabase/functions/_shared/schemas/*.ts` (zod) exported to JSON Schema in `schemas/` at build time.
- iOS `Codable` models mirror them. A test in the pipeline validates sample JSON against both.

## Data flow examples

### Static lesson (offline capable)
1. App opens lesson → reads pack from cache → renders exercises → grades locally.
2. Progress written to SwiftData immediately, queued for sync.
3. Sync job posts progress batches to `/progress/sync` when online.

### Prompt Duel (live)
1. App → `POST /ai/prompt-duel` with prompt text and exercise id.
2. Function: auth → Spark gate → provider call (structured) → validate → ledger spend → log → respond.
3. App renders code, assumptions, question. Learner answers. App sends result to progress sync.

### Purchase
RevenueCat handles purchases (decided 2026-12-03). It validates receipts, receives Apple's server notifications, and tracks subscription state.
1. The RevenueCat SDK is configured with the Supabase user id as the app user id (guests already have an anonymous Supabase user, and linking to Sign in with Apple keeps the same id, so no aliasing is needed).
2. The app shows a RevenueCat Paywall (`RevenueCatUI`) or calls `Purchases.shared.purchase(package:)` for Spark packs.
3. RevenueCat sends a webhook to `POST /revenuecat/webhook` (shared secret in the `Authorization` header). The backend records the event in `purchases`, updates subscription state, and for Spark packs inserts a `purchase` ledger entry, idempotent by transaction id. Refunds (`CANCELLATION` with refund reason) insert a negative entry.
4. The app reads the `pro` entitlement from `CustomerInfo` for instant UI. The backend is the source of truth for Sparks and for paid checks on the server (AI tier, archive, monthly grant), using the state written by the webhook.

## Security

- No secrets in the app binary. AI provider keys only in Supabase secrets.
- JWT required on every function except public content and notifications endpoint (which verifies Apple's signature).
- RLS: users read/write only their rows. Ledger inserts only via functions (service role), never directly from the client.
- Rate limits per user and per IP on AI endpoints.
- Build Challenge HTML sanitized server-side and rendered in a locked-down WKWebView (no network, no navigation, no file access).

## Environments

- `dev` and `prod` Supabase projects.
- App build configurations: Debug (dev backend), Release (prod backend). Base URL and anon key from xcconfig, not hardcoded in Swift.
- Purchases testing: a local `.storekit` configuration file in Debug (RevenueCat supports StoreKit testing) and RevenueCat's sandbox for TestFlight. Separate RevenueCat projects or API keys per environment, keys in xcconfig (RevenueCat public SDK keys are safe to ship).

## Analytics

PostHog Cloud, free tier (decided 2026-12-03). Anonymous distinct id (random UUID, not the Supabase user id), no personal data, no session replay. The event list lives in `17-operations.md`.

## Crash reporting

Apple only: Xcode Organizer crash reports and MetricKit diagnostics. No third-party crash SDK.

## Costs (monthly, early stage)
- Supabase: free tier initially, Pro ($25) when needed (open question for launch).
- Owner's server: already owned (electricity only). Cloudflare Tunnel and Access: free.
- PostHog: free tier (1M events/month).
- AI: covered by $100 Claude credits initially, capped.
- Apple Developer: $99/year.
- Domain: optional.
