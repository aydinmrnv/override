# Backend API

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
| GET | `/content/manifest` | Public | Latest pack version per unit + checksums |
| (Storage) | `packs/{unitId}/v{n}.json.gz` | Public | Content packs, downloaded directly from Storage |

### Profile and progress
| Method | Path | Description |
|---|---|---|
| GET | `/me` | Profile, streak, XP totals, entitlement, Spark balance |
| PATCH | `/me` | Update onboarding answers, daily goal, timezone, reminder time |
| DELETE | `/me` | Deletes the account and all server data (required by Apple). Revokes the Sign in with Apple token. Purchases stay with the Apple ID. |
| POST | `/progress/sync` | Batch upload: lesson completions, exercise attempts, seen items, XP events. Idempotent via client-generated ids. Returns updated streak, XP, Spark balance. |

**`GET /me` response** (decided in issue #2, zod schema in `backend/supabase/functions/_shared/schemas/me.ts`):
```json
{
  "profile": { "id": "uuid", "displayName": null, "experienceLevel": null, "goal": null, "dailyGoalMinutes": null, "timezone": "UTC", "reminderTime": "19:00", "reminderAuto": true, "isGuest": true, "createdAt": "2026-12-03T10:00:00Z" },
  "streak": { "current": 0, "longest": 0, "lastActiveDate": null, "freezes": 0 },
  "xp": { "total": 0 },
  "entitlement": { "isPaid": false, "plan": "free", "expiresAt": null },
  "sparks": { "balance": 0 }
}
```
`plan` is `free`, `subscription`, or `lifetime`. `liveAI` availability and the next monthly grant date (`19-screens.md` gaps) are added when the AI gate and grants exist.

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
| POST | `/ai/prompt-duel` | `{ goalId, prompt (≤ the goal's cap, at most 400), language? }` | `PromptDuelResponse` (built, issue #72; costs 1 Spark through the AI gate) |
| POST | `/ai/build` | `{ challengeId, prompt (≤600), attempt }` | `BuildResponse` |
| POST | `/ai/teach-back` | `{ exerciseId, answer (≤300) }` | `TeachItBackResponse` (built, issue #73; costs 1 Spark through the AI gate) |
| POST | `/ai/explain-bug` | `{ itemId, answer (≤300) }` | `TeachItBackResponse` (graded against the bug's stored explanation) |
| POST | `/ai/pool-fallback` | `{ type, unitId, concept, difficulty }` | Exercise item (flagged `unverified`) |

### Daily Bug
| Method | Path | Description |
|---|---|---|
| GET | `/daily-bug` | Today's item (by user timezone) + whether solved |
| GET | `/daily-bug/archive` | Past Daily Bugs (paid only, `NOT_ENTITLED` otherwise) |
| POST | `/daily-bug/result` | `{ date, solved, timeMs }` → returns percentile and share text |

### Purchases
| Method | Path | Auth | Description |
|---|---|---|---|
| POST | `/revenuecat/webhook` | Shared secret | RevenueCat webhook receiver (decided 2026-12-03, replaces `/iap/verify` and `/iap/notifications`). Handles `INITIAL_PURCHASE`, `RENEWAL`, `NON_RENEWING_PURCHASE`, `CANCELLATION`, `EXPIRATION`, `BILLING_ISSUE`, `PRODUCT_CHANGE`. Records purchases, updates subscription state, credits Spark packs and monthly grants, debits refunds. Idempotent by event id and transaction id. |
| GET | `/founding-remaining` | Public | Remaining founding lifetime spots, counted from founding purchases minus refunds (also read by the website, cached 5 minutes) |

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
