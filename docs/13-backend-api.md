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
| PATCH | `/me` | Update the setup answers and learner profile, daily goal, timezone, reminder time |
| DELETE | `/me` | Deletes the account and all server data (required by Apple). Revokes the Sign in with Apple token. Purchases stay with the Apple ID. |
| POST | `/progress/sync` | Batch upload: lesson completions, exercise attempts, seen items, XP events, unit skips (`unitSkips`). Idempotent via client-generated ids. Returns updated streak, XP, Spark balance. |

**`GET /me` response** (decided in issue #2, zod schema in `backend/supabase/functions/_shared/schemas/me.ts`):
```json
{
  "profile": {
    "id": "uuid", "displayName": null, "dailyGoalMinutes": null, "timezone": "UTC", "reminderTime": "19:00", "reminderAuto": true, "isGuest": true, "createdAt": "2026-12-03T10:00:00Z",
    "shippedLevel": "prototype", "gitLevel": "aiDoesIt", "aiTools": ["chat", "appBuilder"], "buildGoal": "website",
    "learnerProfile": "builder", "toolFamily": "appBuilder", "setupCompletedAt": "2026-12-04T09:00:00Z"
  },
  "streak": { "current": 0, "longest": 0, "lastActiveDate": null, "freezes": 0 },
  "xp": { "total": 0 },
  "entitlement": { "isPaid": false, "plan": "free", "expiresAt": null },
  "sparks": { "balance": 0 }
}
```
`plan` is `free`, `subscription`, or `lifetime`. The setup fields (values in `12-data-models.md`, "Setup answers and learner profile") are all null until setup is done. `experienceLevel` and `goal` (old onboarding answers) are removed from the response by issue #111. `liveAI` availability and the next monthly grant date (`19-screens.md` gaps) are added when the AI gate and grants exist.

**`PATCH /me` body** (every field optional, at least one required, unknown fields rejected):
```json
{
  "shippedLevel": "realUsers", "gitLevel": "usesIt", "aiTools": ["aiEditor", "chat"], "buildGoal": "product",
  "learnerProfile": "shipper", "toolFamily": "editorAndTerminal",
  "dailyGoalMinutes": 10, "timezone": "Europe/Sofia", "reminderTime": "19:30", "reminderAuto": false
}
```
- **Setup group:** `shippedLevel`, `gitLevel`, `aiTools`, `buildGoal`, `learnerProfile`, and `toolFamily` are sent together or not at all (S3 and Redo setup always send the full set). A partial set returns `VALIDATION_ERROR`.
- **Values** are the enums in `12-data-models.md`. `aiTools` has 1 to 4 unique values from `chat`, `appBuilder`, `aiEditor`, `terminalAgent`, or is exactly `["none"]`. Anything else returns `VALIDATION_ERROR`.
- The server stores `learnerProfile` and `toolFamily` as sent (the device derives them, `19-screens.md` S3) and sets `setupCompletedAt` to now whenever the setup group is written.
- Learners can only change their own profile (the user id comes from the JWT, never from the body).
- **Response:** the full `GET /me` body after the update.

**`unitSkips` in `POST /progress/sync`:**
```json
{ "unitSkips": [ { "clientEventId": "uuid", "unitId": "u02", "method": "quickCheck", "correct": 4, "total": 5, "at": "2026-12-04T09:05:00Z" } ] }
```
- `method` is `quickCheck` or `testOut`. The server sets `unit_progress.status` to `skipped` with `skip_method` and `skipped_at`, unless the unit is already `completed` or `skipped` (then the event is accepted and ignored).
- The server checks the pass mark: `quickCheck` needs `total` 5 and `correct` at least 4; `testOut` needs `correct / total` at least 0.8. An event that fails it is rejected on its own: the server does not apply it, still applies every other event in the batch, and lists it in the response as `rejectedUnitSkips: [{ "clientEventId": "uuid", "code": "VALIDATION_ERROR" }]`. The app drops rejected events from its queue and never retries them, so one bad skip never blocks the rest of the learner's progress (the app only sends passed attempts as skips, so this is a guard against client bugs). A malformed body (wrong types, unknown fields) still fails the whole request with `VALIDATION_ERROR`.
- A quick check skip writes no XP event. A test out sends its checkpoint XP as a normal XP event.

### Sparks
| Method | Path | Description |
|---|---|---|
| GET | `/sparks` | Balance + recent ledger entries |
| POST | `/sparks/claim-daily` | Grants today's free allowance if not yet claimed (server checks date in user's timezone) |
| POST | `/sparks/spend-pool` | Records a pool AI exercise use (free users), body `{ itemId }` |

### AI (all pass the Spark gate, see 06-ai-system.md)
| Method | Path | Body | Response |
|---|---|---|---|
| POST | `/ai/prompt-duel` | `{ goalId, prompt (≤400), language }` | `PromptDuelResponse` |
| POST | `/ai/build` | `{ challengeId, prompt (≤600), attempt }` | `BuildResponse` |
| POST | `/ai/teach-back` | `{ exerciseId, answer (≤300) }` | `TeachItBackResponse` |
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
