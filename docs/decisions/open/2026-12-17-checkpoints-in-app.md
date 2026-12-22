# Checkpoints and test out in the app: choices where docs were silent

Picked the simplest option that fits the docs, for #65.

- **Next unit waits for the checkpoint.** A unit's checkpoint sits in the lesson order: once the unit's playable lessons are done it is current, and the next unit's lessons stay locked until it is passed. A checkpoint with no content yet (units 1 to 5, 10 to 12 today) is coming soon and never blocks.
- **Test out marks everything up to the checkpoint.** Passing a locked checkpoint marks every lesson and earlier checkpoint up to it complete, coming soon lessons included, so they show as done once they ship. Boss levels are never marked. The marked lessons earn no XP and don't count toward the daily goal.
- **XP.** A pass earns 50 XP. Checkpoint answers earn no per-question XP. Retaking a passed checkpoint earns half (25), like a replay. A fail earns nothing.
- **Daily goal and streak.** A passed checkpoint counts as one lesson toward the daily goal and the streak. A failed attempt saves nothing, like quitting a lesson.
- **Intro is a sheet that fits its content.** The checkpoint card (S30) opens as a sheet as tall as its text, with "Start checkpoint" and "Not now", and scrolls when it is taller than the screen. It was a popover until #289, which cut it off on small phones and at large text.
- **Left out for now.** The missed concepts list and the "Replay lesson {n}" suggestion on a fail (S31), because exercise concepts are slugs with no display names yet. The `checkpoint_result` analytics event waits for the analytics service.
- **`unit_progress` is local.** One row per unit whose checkpoint was passed, holding the lessons a test out marked. A test out that spans several units keeps every marked lesson on the checkpoint's own unit row. Server sync comes with progress sync.

Confirm or change.
