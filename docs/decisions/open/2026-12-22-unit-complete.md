# Unit complete on lesson complete

Issue #301. Choices made where S29 was silent:

- **What finishes a unit.** The title "Unit {n} complete" shows when a lesson is the last of its unit's lessons to be finished for the first time. The checkpoint and the boss level do not count, since the checkpoint has its own result screen. Replays never show it.
- **No "+10 {Sparks}" chip yet.** `grant_spark_bonus` accepts the reason `unit_complete`, but nothing calls it, so no Sparks are granted. A chip would promise Sparks the learner does not get.

What would change it: a server grant in `sync_progress` (once per unit, like streak milestones). The chip can follow in the same change.
