# Architecture

## System diagram

```
┌──────────────────────────┐        HTTPS (JWT)        ┌───────────────────────────────┐
│ iOS app (SwiftUI)        │ ────────────────────────► │ Supabase Edge Functions (TS)  │
│ - Lessons, exercises     │                           │ - /ai/* (Prompt Duel, Build,  │
│ - SwiftData cache        │ ◄──────────────────────── │   Teach It Back, fallback)    │
│ - StoreKit 2             │                           │ - /sparks, /progress, /daily  │
│ - Foundation Models      │                           │ - /iap (transaction verify)   │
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
│ generate/verify/publish  │                              │ Notifications V2 → /iap   │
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
- Website: landing page, waitlist, `/privacy`, `/terms`, `/support`, founding spots counter (reads `/iap/founding-remaining`).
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
1. App purchases via StoreKit 2 → gets signed transaction.
2. App → `POST /iap/verify` with the signed transaction (JWS). Backend verifies with Apple's App Store Server API library, records purchase, grants entitlements or Sparks.
3. App Store Server Notifications V2 → `/iap/notifications` keeps subscription state current (renewals, refunds, expirations).
4. App checks entitlement locally via `Transaction.currentEntitlements` for instant UI, backend is the source of truth for Sparks.

## Security

- No secrets in the app binary. AI provider keys only in Supabase secrets.
- JWT required on every function except public content and notifications endpoint (which verifies Apple's signature).
- RLS: users read/write only their rows. Ledger inserts only via functions (service role), never directly from the client.
- Rate limits per user and per IP on AI endpoints.
- Build Challenge HTML sanitized server-side and rendered in a locked-down WKWebView (no network, no navigation, no file access).

## Environments

- `dev` and `prod` Supabase projects.
- App build configurations: Debug (dev backend), Release (prod backend). Base URL and anon key from xcconfig, not hardcoded in Swift.
- StoreKit testing with a local `.storekit` configuration file in Debug.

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
