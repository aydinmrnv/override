# Progress sync rules

Raised in issue #31 (`POST /progress/sync`). These are the simplest choices that fit the docs; each can change without a data migration.

- **What counts as a streak day:** a local day (profile timezone) with at least one completed lesson, replays included. `dailyGoalMinutes` does not change it yet (docs/14-gamification.md says "default: complete 1 lesson").
- **Late events:** completions are a union, so every event is stored once by its client id. The streak only moves forward: a day on or before `last_active_date` that arrives late (another device, a long offline queue) is stored but does not rewrite the streak. Days inside one batch are applied in date order.
- **Freezes:** a gap of missed days is covered when enough freezes are left (one per missed day), otherwise the streak restarts at 1. Paid learners are topped up to 2 at the start of each month (not added on top). Free learners earn 1 at 7 and 30 days, once ever, like the Spark bonus (`streak-7`, `streak-30`).
- **Displayed streak:** the stored count only changes when a lesson syncs, so responses show 0 once the missed days are more than the freezes left. `GET /me` still returns the stored count; it should use the same rule.
- **Timestamps:** `occurredAt` comes from the device. A future time is clamped to the server's now; past times are trusted.
- **XP:** lesson XP rides on `lesson_complete` (the server writes the `xp_events` row with the same client id). Caps per event: 500 for a lesson, 100 for other XP.
- **Seen items:** the latest `seen_at` wins.
- **App queue:** JSON in the shared `UserDefaults`, not SwiftData yet (docs/10-ios-app.md names SwiftData). Batches of 200. A batch leaves the queue only after the server stored it; a batch rejected as `VALIDATION_ERROR` is dropped so it can't block the queue. Uploads run after each lesson, on app open, and when the account changes.
- **Guest to Apple:** linking keeps the same user id, so nothing moves. Switching to an Apple ID that already has an account (the conflict path from the guest mode question) sends the events still queued on the device to that account, and guest progress already on the server is merged by `POST /progress/merge-guest` (issue #212, see 2026-12-18-guest-progress-merge.md).
- **Sign out:** uploads the queue first. If that fails (offline), the queued events are lost with the local data.
- **Not built yet:** the 60 per hour rate limit (docs/13-backend-api.md), the lesson complete streak row (needs the sync answer before the screen shows), and the milestone celebration.
