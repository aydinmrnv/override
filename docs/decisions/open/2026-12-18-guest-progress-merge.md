# Guest progress merge (issue #212)

When a guest taps "Use that progress" (S44) to switch to an Apple ID that already has an account, the app keeps the guest's access token, signs in, and calls `POST /progress/merge-guest` with it. The server checks that the token belongs to an anonymous user other than the caller, runs `merge_guest_progress`, then deletes the guest. Picked the simplest rules where docs are silent:

- Lessons, exercise attempts, and XP events are a union, deduplicated by client event id (same as sync), so nothing counts twice.
- Unit progress keeps the earliest checkpoint pass and any test out; seen items keep the latest time; a Daily Catch day both accounts played keeps the account's own result.
- The account keeps its own current streak and freezes; `longest` becomes the larger of the two. Merging two streaks into one has no clear rule in docs/14-gamification.md.
- Sparks are not merged: grants are per account and the ledger is append-only, and a guest balance moving across accounts would let a device farm daily grants.
- A failed merge never blocks the switch. The guest then stays on the server, as before.
- The device record (SwiftData) already holds the guest's lessons, so the path looks the same after the switch.

Confirm or change.
