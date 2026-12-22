# Owner setup checklist

Everything in the app and backend is built to run without these. Each item below switches one thing on. Do them roughly in this order; each line says what stays off until it is done. Secrets go in with `supabase secrets set`, never in a file in the repo. Details for each step live in the linked doc.

App Store submission stays on hold until the owner has tested the app (see `docs/tester/test-plan.md`).

## 1. Supabase project (needed for anything online)

- [ ] Create the dev project (and later prod, on a paid plan, see #94). `supabase link`, `supabase db push`, `supabase functions deploy`, `supabase config push` from `backend/` (`backend/README.md` "Deploying to the dev project").
- [ ] Authentication: enable Anonymous sign-ins, Apple provider with the bundle id as client id, and manual linking (`backend/README.md` "Sign in with Apple setup").
- [ ] Put the project URL and anon key in the app: `API_BASE_URL` and `SUPABASE_ANON_KEY` in `ios/Config/Secrets.Release.xcconfig` (gitignored). Debug uses the local stack at `127.0.0.1:54321`.

Without it: the app runs fully offline as a guest. Sign in, sync, Sparks balance, live AI exercises, and the Daily Catch from the server are off.

## 2. Apple Developer

- [ ] App ID for `one.nullstack.learn` with Sign in with Apple; App Group `group.one.nullstack.learn` (widget).
- [ ] Sign in with Apple key (`.p8`), then `supabase secrets set APPLE_TEAM_ID=... APPLE_KEY_ID=... APPLE_CLIENT_ID=one.nullstack.learn APPLE_PRIVATE_KEY="$(cat AuthKey_XXXX.p8)"`.
- [ ] Xcode Cloud workflow for TestFlight builds (#93).

Without the key: account deletion still works but does not revoke the Apple token (needed before App Store review).

## 3. App Store Connect and RevenueCat (money)

- [ ] Create the 7 products in App Store Connect with the ids and prices in `docs/08-monetization.md` "Store setup" (annual has the 14-day free trial).
- [ ] RevenueCat project: entitlement `pro` on the 4 plan products, offerings `founding` (current) and `standard`, a RevenueCat Paywall on each.
- [ ] Public Apple SDK key in `REVENUECAT_API_KEY` (`ios/Config/Secrets.Release.xcconfig`).
- [ ] Webhook: `supabase secrets set REVENUECAT_WEBHOOK_AUTH=$(openssl rand -hex 32)`, then the same value in RevenueCat Integrations > Webhooks (`backend/README.md` "RevenueCat webhook").
- [ ] v2 secret key for customer deletion: `supabase secrets set REVENUECAT_SECRET_API_KEY=sk_... REVENUECAT_PROJECT_ID=...`.

Without them: the app uses plain StoreKit with `Products.storekit` locally, so purchases can be tested in Xcode but not sold. Spark packs bought on device are not credited on the server until the webhook is on.

## 4. AI providers

- [ ] `supabase secrets set ANTHROPIC_API_KEY=...` (live exercises: Prompt Duel, Teach It Back, Explain). Optional fallback: `GEMINI_API_KEY`. Models and prices have defaults (`docs/06-ai-system.md`).
- [ ] Same two keys in your shell on the machine that runs the pipeline, then record runs per unit: `pnpm content record --unit s01` (`pipeline/README.md`). This unlocks the held exercise types (Predict, Build the Prompt, Which is better) in units 1 to 12 (#135).

Without them: live exercises show their static fallback, and lessons use the static item types only.

## 5. Spend alerts

- [ ] `supabase secrets set RESEND_API_KEY=... ALERT_EMAIL_TO=you@... ALERT_EMAIL_FROM=alerts@yourdomain` (a verified Resend sender).

Without them: the daily AI spend cap still applies; you just get no email when it is near.

## 6. Analytics

- [ ] PostHog Cloud project, public key in `POSTHOG_API_KEY` (`ios/Config/Secrets.Release.xcconfig`).

Without it: analytics are off (nothing is sent).

## 7. Website and legal

- [ ] Fill `contactEmail`, `legalEntity`, `governingLaw`, `effectiveDate` in `web/site.config.json` (`pnpm build:release` fails until set), and get the Terms and Privacy pages reviewed.
- [ ] Host the site (#11) and put its address in `WEBSITE_BASE_URL` (`ios/Config/Base.xcconfig`).

Without it: Profile and the paywall link to Apple's standard EULA for Terms, and the Privacy policy and Support links are hidden.

## 8. App Store submission (on hold)

- [ ] Answers and review notes are drafted in `docs/20-app-store-submission.md`. Submit only after your own testing.
