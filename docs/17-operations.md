# Operations

How Override runs outside the app: hosting, the owner's server, analytics, privacy, CI, backups, monitoring, and the launch checklist. Decided 2026-12-03 (planning round 2) unless marked open.

## Hosting map

| What | Where | Why |
|---|---|---|
| Auth, database, Edge Functions (AI, IAP, Daily Catch, sync), content packs | Supabase cloud (`dev` and `prod` projects) | The app needs these to be up. Managed uptime, backups, TLS. |
| Website (landing, waitlist, `/privacy`, `/terms`, `/support`) | Owner's server | The owner prefers to self-host whatever is not app-critical. |
| Waitlist signups | Owner's server | Lives with the website. |
| Content pipeline, review tool, Docker sandboxes | Owner's server | Heavy jobs, lots of RAM, runs batches unattended. |
| Supabase database backups | Owner's server | Nightly copy outside Supabase. |
| Analytics | PostHog Cloud (free tier) | Funnels and retention without running ClickHouse. |
| Purchases and paywalls | RevenueCat (free up to $2,500 monthly tracked revenue, then 1%) | Receipt validation, subscription state, remote paywalls, A/B tests. |
| Crash reports | Xcode Organizer + MetricKit | No SDK, no privacy label impact. |
| CI | GitHub Actions (tests), Xcode Cloud (TestFlight) | See CI below. |

Rule: **the app must never depend on the owner's server.** If the home server or home internet is down, lessons, live AI, purchases, and sync keep working.

## Owner's server (Dell R720xd)

- **Hardware:** Dell PowerEdge R720xd, 256 GB RAM, at home.
- **Exposure:** Cloudflare Tunnel (`cloudflared`). No open router ports, home IP hidden, free TLS, DDoS protection, survives IP changes.
- **Admin access:** the review tool and any admin page sit behind **Cloudflare Access** (email one-time code for the owner only). SSH only over the local network or Tailscale, never through the tunnel.
- **Layout:** one Docker Compose project in `server/` in this repo:

| Service | Purpose | Public? |
|---|---|---|
| `cloudflared` | Tunnel to Cloudflare | n/a |
| `web` | Static site (landing, legal pages, support) | Yes |
| `waitlist-api` | `POST /api/waitlist` (email + source), rate limited, double opt-in email | Yes |
| `db` | Postgres for the waitlist | No |
| `review` | Pipeline review tool (approve, reject, edit) | Behind Cloudflare Access |
| `backup` | Nightly `pg_dump` of Supabase prod and the waitlist DB | No |
| Sandboxes | Docker images for JS, Python, Git, web checks. Started by the pipeline per job, no network. | No |

- **Updates:** OS security updates weekly (unattended-upgrades or equivalent). Rebuild containers monthly.
- **Power and internet loss:** website goes down, app unaffected. Cloudflare serves a cached copy of the static pages where possible.

## Website

- Static pages, built from `web/` in this repo, served by the `web` container.
- **Pages:** `/` (landing with waitlist form and founding spots counter), `/privacy`, `/terms`, `/support` (FAQ + contact email), `/delete-account` (how to delete, links to the in-app flow).
- **Founding spots counter:** the only public number. Read from Supabase `/founding-remaining`, cached 5 minutes.
- **Waitlist:** double opt-in. Store email, signup time, source (UTM), confirmed flag. Export for the launch email. No third-party form tool.
- **Domain:** bought after the name check (issue #10). Until then a temporary hostname on a domain the owner already has, or the tunnel's hostname.
- Brand words come from one config file so a rename is one edit: the build reads them from `ios/LearnKit/Brand/Brand.swift`. Site facts (contact email, legal entity, governing law, effective date) are in `web/site.config.json`.
- **Build:** `pnpm build` in `web/` renders `web/src` into `web/dist`, one folder per page (`/privacy/`, `/terms/`, `/support/`, `/delete-account/`). Use `pnpm build:release` for anything that goes live: it fails while a site fact is unset. CI builds the site and checks links and em dashes.

## Analytics (PostHog Cloud)

- Free tier: 1M events/month. Choose the EU or US region once and keep it.
- **Identity:** a random install UUID as the distinct id. Never the Supabase user id, never email or name.
- **Off:** session replay, autocapture, IP capture (`$ip` discarded), feature flags at launch.
- **Opt-out:** toggle in Settings > Privacy ("Share anonymous usage data", on by default; anonymous analytics does not require ATT).
- **Setup (owner):** put the project key in `POSTHOG_API_KEY` (ios/Config/Secrets.*.xcconfig) and the region host in `POSTHOG_HOST` (default US Cloud). Turn on "Discard client IP data" in the PostHog project settings. With no key the app sends nothing. Client choices are in `decisions/open/2026-12-18-analytics-client.md`.
- **App Privacy label:** PostHog data is anonymous and never used for tracking. On the label, Usage Data (Product Interaction) and Diagnostics (Performance Data) are still marked linked, because the server stores progress and AI call stats by user id; the install id is Device ID, not linked. Full answers in `20-app-store-submission.md`.

### Event list

All events are snake_case. Properties never contain free text the learner typed.

| Event | Properties |
|---|---|
| `app_open` | `is_first_open` |
| `onboarding_step` | `step` (`welcome`, `first_puzzle`, `built_so_far`, `ai_coding`, `plan_goal`, `known_topics`, `daily_goal`, `plan`, `notifications`, `sign_in`), `answer` (option key, for choice steps) |
| `onboarding_complete` | `duration_s` |
| `lesson_start` | `lesson_id`, `is_replay` |
| `lesson_complete` | `lesson_id`, `is_replay`, `accuracy`, `duration_s`, `xp` |
| `lesson_quit` | `lesson_id`, `exercise_index` |
| `exercise_answer` | `type`, `lesson_id`, `correct`, `duration_ms`, `is_fallback` |
| `teach_card_view` | `lesson_id`, `card_id` |
| `checkpoint_result` | `unit_id`, `score`, `passed`, `is_test_out` |
| `boss_step_result` | `unit_id`, `step`, `passed` |
| `ai_request` | `kind` (`prompt_duel`, `teach_back`, `explain_bug`; `build` returns with Build Challenge), `result` (`ok`, `cap_fallback`, `offline`, `no_sparks`, `error`), `latency_ms` |
| `hearts_empty` | `lesson_id` |
| `sparks_empty` | `context` |
| `paywall_view` | `trigger` (`onboarding`, `hearts`, `sparks`, `boss`, `settings`, `early_access`, `archive`, `profile`) |
| `purchase` | `product_id`, `is_trial` |
| `spark_pack_purchase` | `product_id` |
| `streak_extended` | `length` |
| `streak_lost` | `length` |
| `streak_freeze_used` | `source` (`paid`, `milestone`) |
| `streak_milestone` | `length` |
| `daily_bug_complete` | `solved`, `time_ms`, `percentile`, `kind` (`hallucination`, `prompt`). Fires for the Daily Catch; name kept. |
| `share_tap` | `kind` (`daily_bug` for the Daily Catch, `milestone`) |
| `notification_open` | `kind` |
| `sign_in` | `method` (`apple`) |
| `account_deleted` | (none) |

Funnels to build first: onboarding (open → first AI mistake caught → onboarding complete), first lesson, paywall (view → trial → paid), day 1 / day 7 retention.

## Privacy and legal

- **Privacy policy** and **terms** at `/privacy` and `/terms` on the website, linked from the paywall, Settings, and App Store Connect. Drafted from templates; legal review is an open question.
- **What is collected:** purchase history through RevenueCat (keyed by the Supabase user id), Sign in with Apple id (and relay email if shared), progress, XP, streak, Spark ledger, purchases, AI call logs (truncated prompt text only on errors), anonymous analytics.
- **What is sent to AI providers:** only the text the learner typed for a live exercise, plus the exercise context. No names, emails, or ids.
- **Age:** 13+. Terms say so; no data knowingly collected from under-13s.
- **Account deletion (Apple requirement):** Settings > Account > Delete account. Calls `DELETE /me`, which deletes all rows for the user, deletes the RevenueCat customer (REST API), revokes the Sign in with Apple token, and keeps only legally required purchase records (anonymized). Guests: "Reset progress" deletes local data and the anonymous session.
- **Data export:** on request by email (support page). Not automated at launch.

## CI

| Job | Runner | Trigger | Does |
|---|---|---|---|
| `ios` | GitHub Actions, macOS | Every PR, push to `main` | Build `LearnApp` and `LearnWidgets`, run Swift Testing and the accessibility audit UI tests |
| `ios-screens` | GitHub Actions, macOS | Every PR, push to `main` | Same build, run every other UI test |
| `pipeline` | GitHub Actions, Ubuntu | PRs touching `pipeline/` or `content/` | `pnpm test`, schema checks, `pnpm content verify` on changed content (Docker available on Ubuntu runners) |
| `backend` | GitHub Actions, Ubuntu | PRs touching `backend/` | Deno lint and tests for Edge Functions, migration lint |
| `web` | GitHub Actions, Ubuntu | PRs touching `web/` or `server/` | Build the static site, check links, scan for em dashes in copy |
| TestFlight | Xcode Cloud | Tag `v*` or manual | Archive, sign, upload to TestFlight |

- The repo is public, so standard GitHub Actions runners cost nothing, but only 5 macOS jobs run at a time. If it goes private again, macOS minutes are limited (10x multiplier): then put the iOS tests back in one job, or move them to Xcode Cloud (25 free hours/month).
- Required checks on `main`: `ios` and `ios-screens`, plus `pipeline`/`backend`/`web` when their paths change.

## Environments and secrets

- Supabase `dev` and `prod`. App Debug uses `dev`, Release uses `prod` (xcconfig).
- Secrets: AI provider keys, the RevenueCat webhook secret and REST API key, and the service role key live in Supabase secrets. The RevenueCat public SDK key goes in the xcconfig. Server secrets (Cloudflare tunnel token, backup credentials) in `server/.env` on the server only, never committed. CI secrets in GitHub Actions secrets.
- PostHog project key is a public client key; it goes in the xcconfig.

## Backups and restore

- **Supabase prod:** nightly `pg_dump` to the server at 03:00 UTC, kept 30 days, plus monthly copies kept 12 months. Encrypted at rest.
- **Restore test:** monthly, restore the latest dump into a scratch Postgres container and run a row-count check. Calendar reminder.
- **Waitlist DB:** same nightly job.
- **Content:** the source of truth is git (`content/`) and versioned packs in Supabase Storage. Nothing extra to back up.

## Monitoring and alerts

| What | How | Alert |
|---|---|---|
| AI spend | `ai_calls` daily sum per tier | Email when either tier passes 80% of its daily cap; daily summary |
| Edge Function errors | Supabase logs, error-rate query | Email when error rate > 5% over 15 minutes |
| Purchases | RevenueCat dashboard and webhook deliveries to `/revenuecat/webhook` | RevenueCat webhook failure emails; email on refund spikes |
| Website up | Cloudflare health check or Uptime Kuma on the server, checking from outside | Email when down > 5 minutes |
| Backups | Backup job writes a status row | Email if no successful backup in 26 hours |
| Crashes | Xcode Organizer | Weekly check |

## Incident playbook (short)

- **AI cost spike:** lower the caps in config (takes effect immediately), check `ai_calls` for abusive users, rate-limit or block them. Fallbacks keep lessons working.
- **AI provider down:** the backend falls back to the secondary provider once; after that, fallbacks.
- **Supabase down:** lessons still work offline; sync queues locally. Post a status note on the website.
- **Bad content shipped:** publish a fixed pack version; the app picks it up on next launch. Mark the bad item id as retired in the manifest.

## Launch checklist

- [ ] Name cleared, App Store name reserved, domain bought, website moved to the domain.
- [ ] Privacy policy, terms, support page live. URLs in App Store Connect.
- [ ] App Privacy labels filled in as in `20-app-store-submission.md` (PostHog usage data, purchases via RevenueCat, user content for live AI).
- [ ] Age rating questionnaire answered and overridden to 13+ (`20-app-store-submission.md`); live AI moderation described in review notes.
- [ ] Account deletion works end to end (signed-in and guest).
- [ ] StoreKit products approved: monthly, annual with trial, founding lifetime, standard lifetime, 3 Spark packs.
- [ ] App Store server notifications URL points to RevenueCat; RevenueCat webhook points to prod `/revenuecat/webhook`; App Store Connect API key added to RevenueCat.
- [ ] AI caps set, alerts tested, fallbacks present for every live exercise.
- [ ] Backups running for 7 days, one restore tested.
- [ ] Review notes for Apple pasted from `20-app-store-submission.md`: guest mode needs no login; how to reach a live AI exercise and a boss level; sandbox purchase steps.
- [ ] TestFlight metrics checked against `15-roadmap.md` targets.
