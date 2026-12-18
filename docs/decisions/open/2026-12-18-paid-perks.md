# Paid perks choices (early access, freezes)

Issue #86. Docs were silent on these, so the simplest option was picked:

- **Early access is a unit field, `freeFrom` (`YYYY-MM-DD`).** Paid learners play the unit as soon as it ships; free learners see it locked until that day in their own time zone. No unit has it today, so nothing changes until a new unit sets it.
- **A free learner's early access unit never blocks the path.** Its nodes are locked (no test out), the next unit's lessons stay reachable, and any tap opens the paywall.
- **Early access is checked in the app only for now.** Units ship inside the app bundle today; server-side gating belongs with content pack downloads (#38), where an early access pack can be served to paid learners only.
- **Streak freezes** were already built in PR #166 (2 a month for paid, used automatically, tests in `StreakTests`). No change.
- **Daily Catch archive** is built with the Daily Catch endpoint and screen (#48, #49), with the paid check on the server (`NOT_ENTITLED`).

Confirm or change.
