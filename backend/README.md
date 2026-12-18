# Backend

Supabase project for the app: Postgres (with Row Level Security), Auth (Sign in with Apple and anonymous guests), Storage (content packs), and Edge Functions (TypeScript on Deno).

Docs: `docs/09-architecture.md`, `docs/12-data-models.md`, `docs/13-backend-api.md`.

## Layout

```
backend/
  deno.json                     Deno tasks: test, check, lint, fmt
  supabase/
    config.toml                 Local stack config (no secrets, uses env())
    seed.sql                    Empty on purpose
    migrations/                 SQL migrations. Never edit one that has been applied.
    tests/database/             pgTAP tests (RLS, row isolation, Spark ledger, entitlements)
    functions/
      _shared/                  errors.ts, auth.ts, db.ts, schemas/ (zod)
      me/                       GET /me
```

## Local setup

Requirements: Docker Desktop (running), the Supabase CLI, and Deno 2.

```sh
cd backend
supabase start          # starts the stack and applies every migration
supabase status         # prints local URLs and the local demo keys
```

`supabase start` also serves the Edge Functions at `http://127.0.0.1:54321/functions/v1/<name>`.

Reset the local database (re-applies migrations from scratch):

```sh
supabase db reset
```

Stop everything with `supabase stop`.

## Tests

```sh
cd backend
supabase test db                 # pgTAP: RLS on every table, row isolation, append-only ledger, entitlements
deno task test                   # Edge Function unit tests (no stack needed)
deno task lint && deno task check
supabase db lint                 # schema lint
```

`GET /me` end to end against the local stack (signs up a guest, checks the documented shape and balance 0):

```sh
eval "$(supabase status -o env | grep -E '^(API_URL|ANON_KEY)=')"
SUPABASE_LOCAL_URL=$API_URL SUPABASE_LOCAL_ANON_KEY=$ANON_KEY deno task test
```

Without those two variables the integration test is skipped.

## Access model

- RLS is enabled on every table (a test fails if a new table forgets it).
- Learners can only read their own rows. `anon` has no table access at all.
- Learners never write tables directly. Every write goes through an Edge Function that uses the service role (`progress/sync`, `PATCH /me`, the Spark gate, the RevenueCat webhook).
- `spark_ledger` is append-only: no client inserts, updates, or deletes, and a trigger blocks `UPDATE` and `TRUNCATE` for everyone. The balance is `sum(delta)` (`public.spark_balance(user_id)`, service role only). Account deletion still removes ledger rows through the cascade from `auth.users`.
- `daily_bugs` and `content_packs` have no client policies. The app reads them through endpoints.
- A trigger creates the `profiles` and `streaks` rows for every new auth user, guests included.
- The `content-packs` Storage bucket is public read. Only the service role uploads.

## Edge Functions

Every function:
- verifies the user itself with `requireUser` (`_shared/auth.ts`), so `verify_jwt = false` is set per function in `config.toml` and even a missing token returns the standard error format,
- validates input with zod and rejects unknown fields,
- returns errors as `{ "error": { "code", "message", "details" } }` (`_shared/errors.ts`),
- uses the service role client from `_shared/db.ts` and filters every query by the user id.

When adding a function, add a `[functions.<name>]` block with `verify_jwt = false` to `config.toml` (public endpoints such as `/content/manifest` and the webhook do their own checks).

## Environment variables

Edge Functions (set automatically by Supabase, locally and in the cloud, never commit them):

| Variable | Used by |
|---|---|
| `SUPABASE_URL` | `_shared/db.ts` |
| `SUPABASE_SERVICE_ROLE_KEY` | `_shared/db.ts` (service role, server only) |

Supabase CLI (only when you run the local stack with Sign in with Apple, or push config):

| Variable | Meaning |
|---|---|
| `SUPABASE_AUTH_EXTERNAL_APPLE_CLIENT_ID` | Comma-separated Apple client ids. For the native app this is the iOS bundle id. Add a Services ID only if web sign-in is ever needed. |
| `SUPABASE_AUTH_EXTERNAL_APPLE_SECRET` | Only needed for web (OAuth) sign-in with Apple. Native sign-in with an ID token does not need it. Leave empty. |

Put local values in `backend/supabase/.env` (git-ignored). Later secrets (AI provider keys, RevenueCat webhook secret) go in with `supabase secrets set`, never in a file in the repo.

The app reads the project URL and the anon (publishable) key from an xcconfig per build configuration, never from Swift source.

## RevenueCat webhook

`POST /revenuecat/webhook` (function `revenuecat`) records purchases, keeps subscription state, and credits Spark packs. To switch it on:

1. Pick a long random secret, for example `openssl rand -hex 32`.
2. `supabase secrets set REVENUECAT_WEBHOOK_AUTH=<secret>` and `supabase functions deploy revenuecat`.
3. RevenueCat dashboard > Project > Integrations > Webhooks: URL `https://<project>.supabase.co/functions/v1/revenuecat/webhook`, Authorization header value `<secret>` (with or without `Bearer `), all events, both environments.
4. Send a test event from the dashboard. It is recorded in `revenuecat_events` with outcome `ignored`.

Without `REVENUECAT_WEBHOOK_AUTH` every request is refused. The app logs in to RevenueCat with the Supabase user id, so `app_user_id` is the learner; a purchase under any other id is stored as `unmatched` and moves to the learner on a later `TRANSFER`.

## Sign in with Apple setup (owner, one time)

1. Apple Developer > Certificates, Identifiers & Profiles > Identifiers: open the app's App ID (the neutral bundle id) and enable **Sign in with Apple**.
2. In Xcode, the app target already needs the **Sign in with Apple** capability (part of the accounts milestone).
3. Supabase dashboard (dev project) > Authentication > Sign In / Providers > **Apple**: enable it and put the bundle id in **Client IDs**. Leave the secret key empty (native sign-in uses `signInWithIdToken`, which does not need it).
4. Same page > **Anonymous sign-ins**: enable (guests). Authentication > Sign In / Providers (or Settings) > **Allow manual linking**: enable (guests link Apple to their account; `enable_manual_linking` in `config.toml`, applied by `supabase config push`).
5. Token revocation at account deletion (App Store requirement): Apple Developer > Keys > create a key with **Sign in with Apple** for the App ID and download the `.p8`. Then set the secrets:
   ```sh
   supabase secrets set APPLE_TEAM_ID=<team id> APPLE_KEY_ID=<key id> APPLE_CLIENT_ID=<bundle id> \
     APPLE_PRIVATE_KEY="$(cat AuthKey_<key id>.p8)"
   ```
   Without them `DELETE /me` still deletes the account, logs `apple_revoke_not_configured`, and returns `appleTokenRevoked: false`.
6. Repeat for the prod project before launch.

## RevenueCat customer deletion (owner, one time)

Account deletion also deletes the RevenueCat customer (issue #66). RevenueCat dashboard > Project settings > API keys: create a **v2 secret key** with `customer_information:customers:read_write`, and copy the project id. Then:

```sh
supabase secrets set REVENUECAT_SECRET_API_KEY=<sk_...> REVENUECAT_PROJECT_ID=<project id>
```

Without them `DELETE /me` still deletes the account and logs `revenuecat_customer_not_deleted`.

Guests sign in anonymously. Linking Sign in with Apple to that session keeps the same user id, so progress, Sparks, and the RevenueCat app user id carry over.

## Deploying to the dev project

One time:

```sh
supabase login                                  # opens the browser
supabase link --project-ref <dev-project-ref>   # from backend/
```

Each deploy:

```sh
supabase db push                 # applies new migrations
supabase functions deploy me     # or: supabase functions deploy (all functions)
supabase config push             # auth settings from config.toml (anonymous sign-ins, Apple)
```

Before `supabase config push`, set `SUPABASE_AUTH_EXTERNAL_APPLE_CLIENT_ID` (in `supabase/.env` or the shell), or the push clears the Apple client id.

Check afterwards in the dashboard: Database > Tables shows RLS enabled everywhere, Storage shows the public `content-packs` bucket.
