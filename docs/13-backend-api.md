# Backend API

> Updated 2026-12-17 for the pivot to teaching AI prompting and use: Prompt Duel takes a prompt for a text goal and returns requirement checks, the live pool fallback is removed, `/ai/build` moved to Later with Build Challenge, and the daily puzzle is the Daily Catch in copy. Paths, tables, and event names keep their `daily-bug` names.

Supabase Edge Functions. Base URL from app config. All endpoints require `Authorization: Bearer <supabase JWT>` unless noted. JSON in, JSON out.

## Error format

```json
{ "error": { "code": "OUT_OF_SPARKS", "message": "Not enough Sparks.", "details": {} } }
```

Codes: `UNAUTHORIZED`, `VALIDATION_ERROR`, `OUT_OF_SPARKS`, `RATE_LIMITED`, `DAILY_CAP_REACHED`, `AI_UNAVAILABLE`, `AI_INVALID_OUTPUT`, `NOT_ENTITLED`, `NOT_FOUND`, `INTERNAL`.

The app maps codes to friendly UI (for example `OUT_OF_SPARKS` → Spark packs / paywall sheet).

## Endpoints

### Content
| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/content/manifest` | Public | Latest pack version per unit + checksums, `baseUrl` for downloads, and `retiredItemIds` (`ManifestResponseSchema` in `_shared/schemas/content.ts`) |
| (Storage) | `packs/{unitId}/v{n}.json` | Public | Content packs, downloaded directly from Storage (`baseUrl + path`). Plain JSON: the CDN compresses in transit. |

### Profile and progress
| Method | Path | Description |
|---|---|---|
| GET | `/me` | Profile, streak, XP totals, entitlement, Spark balance |
| PATCH | `/me` | Update daily goal, timezone, reminder time, the learner's plan |
| DELETE | `/me` | Deletes the account and all server data (required by Apple). Revokes the Sign in with Apple token. Purchases stay with the Apple ID. |
| POST | `/progress/sync` | Batch upload: lesson completions, exercise attempts, seen items, XP events. Idempotent via client-generated ids. Returns updated streak, XP, Spark balance. |
| GET | `/progress` | What a new device needs to show the account's path (issue #299): `{ "lessons": [{ "lessonId", "completedAt", "xp", "accuracy" }], "streak", "xp": { "total" }, "dailyGoalMinutes" }`. One entry per lesson (its latest completion), checkpoints included. |
| POST | `/progress/merge-guest` | Body `{ "guestAccessToken" }` from the guest the learner just left (S44 "Use that progress"). Moves that guest's synced progress into the signed-in account and deletes the guest. Returns `{ "merged": true, "lessons", "xp" }`. Rules in `docs/decisions/open/2026-12-18-guest-progress-merge.md` (issue #212). |

**`GET /me` response** (decided in issue #2, zod schema in `backend/supabase/functions/_shared/schemas/me.ts`):
```json
{
  "profile": { "id": "uuid", "displayName": null, "experienceLevel": null, "goal": null, "dailyGoalMinutes": null, "timezone": "UTC", "reminderTime": "19:00", "reminderAuto": true, "isGuest": true, "createdAt": "2026-12-03T10:00:00Z", "learningPlan": null },
  "streak": { "current": 0, "longest": 0, "lastActiveDate": null, "freezes": 0 },
  "xp": { "total": 0 },
  "entitlement": { "isPaid": false, "plan": "free", "expiresAt": null },
  "sparks": { "balance": 0 }
}
```
**`PATCH /me`** (built in issue #211): body with any of `experienceLevel` (`daily`, `weekly`, `sometimes`, `rarely`), `goal` (`work`, `school`, `writing`, `coding`, `everyday`), `dailyGoalMinutes` (1 to 240), `timezone` (IANA name), `reminderTime` (`HH:MM`), `reminderAuto`, `learningPlan` (issue #368, shape in `12-data-models.md`); at least one field, unknown fields rejected, `null` clears an answer. Response: the `GET /me` body. The app sends the daily goal and device time zone, and in a request of its own the learner's plan, after onboarding, after each sign in, and whenever they change (`ProfileSync`); a failed send is retried on the next app open.

**`DELETE /me`** (built in issue #30): body `{ "appleAuthorizationCode"?: string }` (from a fresh Sign in with Apple prompt; guests send `{}` or no body), response `{ "deleted": true, "appleTokenRevoked": boolean }`. The server revokes the Apple token first (when the `APPLE_*` secrets are set), asks RevenueCat to delete the customer with the same id (when `REVENUECAT_SECRET_API_KEY` and `REVENUECAT_PROJECT_ID` are set, issue #66), then deletes the auth user; every learner table cascades, and `purchases`, `ai_calls`, and `ai_requests` keep their rows with `user_id` set to null. A failed revocation or RevenueCat deletion never blocks deletion.

**`POST /progress/sync`** (built in issue #31, zod schemas in `backend/supabase/functions/_shared/schemas/progress.ts`): body `{ "events": [...] }`, 1 to 200 events, each with a unique `clientEventId` (uuid), `occurredAt` (ISO 8601), and a `kind`:
- `lesson_complete`: `lessonId`, `xp` (0 to 500), `accuracy` (0 to 1, optional), `isReplay`
- `exercise_attempt`: `exerciseId`, `type`, `correct`, `timeMs` (optional)
- `seen_item`: `itemId`
- `xp` (outside a lesson): `amount` (1 to 100), `reason` (snake_case)

Response: `{ "streak": { "current", "longest", "lastActiveDate", "freezes" }, "xp": { "total" }, "sparks": { "balance" } }`. One transaction (`sync_progress` in SQL) stores the batch and updates the streak, freezes, and milestone Sparks. Rules: `docs/decisions/open/2026-12-17-progress-sync-rules.md`.

`plan` is `free`, `subscription`, or `lifetime`. After the pivot the two onboarding answers reuse the existing fields: `experienceLevel` holds how often the learner uses AI (`daily`, `weekly`, `sometimes`, `rarely`) and `goal` holds what they use it for most (`work`, `school`, `writing`, `coding`, `everyday`). The app no longer asks or sends them since issue #369; the answers that make the plan are in `learningPlan.answers`. Added when the AI gate and grants exist (`19-screens.md` backend gaps): `liveAI: { "available": true, "reason": null }` so a capped learner opens straight into the fallback, and `sparks.nextGrantAt` (the next monthly grant date).

### Sparks
| Method | Path | Description |
|---|---|---|
| GET | `/sparks` | Balance + recent ledger entries |
| POST | `/sparks/claim-daily` | Grants today's free allowance if not yet claimed (server checks date in user's timezone) |
| POST | `/sparks/spend-pool` | Records a pool AI exercise use (free users), body `{ itemId }` |

Built in issue #68 (zod schemas in `backend/supabase/functions/_shared/schemas/sparks.ts`; `spend-pool` comes with the Spark gate).

**`GET /sparks` response:**
```json
{
  "balance": 38,
  "allowance": { "kind": "daily", "amount": 10, "period": "2026-12-20", "claimed": true },
  "entries": [ { "id": "uuid", "delta": 10, "reason": "daily_grant", "refId": "2026-12-20", "createdAt": "2026-12-20T08:00:00Z" } ]
}
```
`allowance.kind` is `daily` (free, period `YYYY-MM-DD`) or `monthly` (subscription or lifetime, period `YYYY-MM`), in the learner's timezone. `entries` are the 50 most recent, newest first.

**`POST /sparks/claim-daily` response:** `{ "granted": 10, "reason": "daily_grant", "period": "2026-12-20", "alreadyClaimed": false, "balance": 38 }`. Free learners get the daily allowance; paid learners get the monthly allowance through the same call when it is due. Safe to call on every app open.

### AI (all pass the Spark gate, see 06-ai-system.md)
| Method | Path | Body | Response |
|---|---|---|---|
| POST | `/ai/prompt-duel` | `{ goalId, prompt (≤ the goal's cap, at most 400), language? }` (`language` accepted and ignored) | `PromptDuelResponse` (pivot shape in `12-data-models.md`, built in issue #72): the literal assistant's `answer`, `requirementResults` from the goal's stored checks (tier B), and the advisory `promptScore`, `missingIdeas`, `betterPrompt` (tier C). Two model calls, 1 Spark through the AI gate. |
| POST | `/ai/teach-back` | `{ exerciseId, answer (≤300) }` | `TeachItBackResponse` (fixed stored rubric; built, issue #73; costs 1 Spark through the AI gate) |
| POST | `/ai/explain-bug` | `{ itemId, answer (≤300) }` | `TeachItBackResponse`, graded against the item's stored explanation. Used by the Spot the Hallucination Explain step and, in AI for Coding, Spot the Bug. Path kept. Built, issue #74; costs 1 Spark through the AI gate. |
| POST | `/ai/plan` | `{ mode ("onboarding" or "chat"), plan, message? (≤300, required in chat), history? (up to 6 turns) }` | `{ reply, changes: { addUnitIds, removeUnitIds, firstUnitIds, optionalLessonIds, requiredLessonIds }, promptVersion, sparksRemaining }`. Issue #368. Costs 0 Sparks but passes the same gate (rate limits and spend caps). `reply` is null in onboarding. The server only returns ids that exist in the pool; the app applies them with its own rules. No chat history is stored. |

The server looks up the goal, source, and requirements by `goalId` from its live definitions (`_shared/content/live.json`, generated by the pipeline from `content/live/`; only verified definitions are published); the app never sends them. Removed: `/ai/pool-fallback` (a live call can't produce a reviewed key, see `06-ai-system.md`; an exhausted pool repeats seen items, oldest first). Later: `/ai/build` (`{ challengeId, prompt (≤600), attempt }` → `BuildResponse`) returns with Build Challenge.

### Daily Catch (paths keep the `daily-bug` name)
| Method | Path | Description |
|---|---|---|
| GET | `/daily-bug` | Today's item (by user timezone): `{ date, number, kind, itemId, result }`. `kind` is `hallucination` or `prompt`; `result` is `null` until played, else `{ solved, timeMs, topPercent }` |
| GET | `/daily-bug/archive` | `{ entries }`: past days newest first (up to 365, back to #1), same shape as `GET /daily-bug` (paid only, `NOT_ENTITLED` otherwise) |
| POST | `/daily-bug/result` | `{ date, solved, timeMs }` → `{ date, number, kind, solved, timeMs, topPercent, alreadySubmitted }`. One result per learner per day: a repeat returns the first one with `alreadySubmitted: true`. `date` must be the learner's today, yesterday, or tomorrow (offline play posts later). `timeMs` is required when solved, at most 1 hour |

The Daily Catch rotates between Spot the Hallucination (Find mode) and Pick the Better Prompt, from verified pool items (`14-gamification.md`). The schedule is computed from `backend/.../_shared/content/daily-catch.json` (day #1 is its `epoch`; kinds alternate; each kind walks its pool in order), so the app shows the same puzzle offline. A `daily_bugs` row for a date overrides the computed item. `topPercent` is the share of that day's solvers at least as fast, rounded up (1 to 100). The share text is built in the app from `Brand` (the backend has no brand words).

### Purchases
| Method | Path | Auth | Description |
|---|---|---|---|
| POST | `/revenuecat/webhook` | Shared secret | RevenueCat webhook receiver (decided 2026-12-03, replaces `/iap/verify` and `/iap/notifications`). Handles `INITIAL_PURCHASE`, `RENEWAL`, `NON_RENEWING_PURCHASE`, `CANCELLATION`, `EXPIRATION`, `BILLING_ISSUE`, `PRODUCT_CHANGE`. Records purchases, updates subscription state, credits Spark packs and monthly grants, debits refunds. Idempotent by event id and transaction id. |
| GET | `/founding-remaining` | Public | Remaining founding lifetime spots, counted from founding purchases minus refunds (also read by the website, cached 5 minutes) |

**`POST /revenuecat/webhook`** (built in issue #35, function `revenuecat`, SQL in migration `20261218000000_revenuecat_webhook.sql`). The `Authorization` header must equal the `REVENUECAT_WEBHOOK_AUTH` secret (raw or `Bearer`); without the secret every request is refused. Response `{ "received": true, "outcome": "applied" | "ignored" | "unmatched" | "duplicate" }`; a server error returns 500 so RevenueCat retries. One SQL call per event, in one transaction:
- Every event is logged once in `revenuecat_events` (event id is the key, so a retry is a `duplicate` and changes nothing).
- `purchases` has one row per store transaction. `INITIAL_PURCHASE`, `RENEWAL`, `NON_RENEWING_PURCHASE`, `SUBSCRIPTION_EXTENDED` upsert it as active; `CANCELLATION` sets the subscription `cancelled` (paid until it expires); `CANCELLATION` with `cancel_reason` `CUSTOMER_SUPPORT` is a refund (`refunded`, never entitles); `UNCANCELLATION` and `REFUND_REVERSED` restore it; `BILLING_ISSUE` keeps access until `expires_at`; `EXPIRATION` ends it. `PRODUCT_CHANGE`, `TEST`, and other types are recorded only.
- Spark packs credit a `purchase` ledger row with `ref_id` = transaction id; refunds debit the whole pack as `refund` with the same `ref_id`. A unique index on `(reason, ref_id)` makes a second credit or debit impossible.
- The learner is the first app user id (`app_user_id`, `original_app_user_id`, `aliases`; for `TRANSFER`, `transferred_to`) that is a Supabase user id. Otherwise the purchase is `unmatched`: stored without a user, and a later `TRANSFER` moves it (and credits an uncredited pack).
- Monthly paid Sparks are not granted here: the paid learner's `POST /sparks/claim-daily` adds them once per local month.

**`GET /founding-remaining`** (built in issue #87, function `founding-remaining`, no auth, CORS open, `Cache-Control: public, max-age=300` and a 5 minute cache in the function): `{ "total": 500, "remaining": 312, "live": true }`. `remaining` is 500 minus production founding lifetime purchases that are not refunded, never below 0 (SQL `founding_spots_remaining()`). `live` is false at 0. The app picks the `founding` offering while live, `standard` after, and the dashboard's current offering when the count is unknown. The website uses `web/src/founding-counter.js`.

### Referrals (V1.1)
| Method | Path | Description |
|---|---|---|
| GET | `/referrals/link` | User's referral code/link |
| POST | `/referrals/redeem` | Invitee redeems code (once, new accounts only) |

### Leagues (V1.1)
| Method | Path | Description |
|---|---|---|
| GET | `/leagues/current` | Current league standings |

## Implementation notes

- Validate every body with zod. Reject unknown fields.
- `progress/sync` is the only write path for progress; it recomputes streak server-side using the user's timezone and last active date.
- Idempotency: client sends `clientEventId` for every event; unique constraint prevents double counting.
- Rate limits: AI endpoints 30/hour/user and burst 5/minute; sync 60/hour.
- Logging: structured logs with request id. No prompt text in logs except in `ai_calls` when needed for debugging (truncated, and only for errors).
- Two global AI daily spend caps (free and paid tiers) enforced in the AI gate using the `ai_calls` sum for today per tier. Over the cap the endpoint returns `DAILY_CAP_REACHED` and the app uses the pre-generated fallback.

## Not in this API

The waitlist lives on the owner's server with the website (see `17-operations.md`), not in Supabase.
