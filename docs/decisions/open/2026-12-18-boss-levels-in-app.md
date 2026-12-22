# Boss levels in the app: choices where docs were silent

Picked the simplest option that fits the docs, for #89 (app side).

- **Unlock.** A boss level is available once its unit's checkpoint is passed (S32, Part 4 item 23). For a unit whose checkpoint has no content yet, it opens once the unit's playable lessons are done. It is never the current node and never gates the next unit (Part 4 item 2). A test out never marks a boss level complete.
- **Beaten means finished.** A boss level is beaten when every step is answered, right or wrong. Hearts apply for free learners like a lesson; paid learners have unlimited hearts.
- **XP.** 20 per step passed (docs/14-gamification.md), with no lesson or perfect bonus. Playing a beaten boss level again earns half, with no hearts lost.
- **Free preview.** Free learners play `freePreviewSteps` graded steps (the scenario teach card doesn't count). Continue on that step's result opens the paywall (trigger `boss`). A purchase goes on to step 2 in place; closing the paywall ends the run without saving. If the preview step is the last step, the boss level simply finishes.
- **No `.boss` runner mode.** The runner tells a boss level by `lesson.step == .boss`, so a normal run uses `.lesson` and a replay uses `.replay`. The `BossStepTracker` row of step dots (S33) is left out; the progress bar shows the steps.
- **Intro is a sheet that fits its content.** The boss card (S32) opens as a sheet like the checkpoint card (a popover until #289), with the task, "Boss level", the step count, the time, and "Start", "Try the first step free" or "Play again (half XP)", plus "Not now". It skips the per-step goal rows and the Sparks cost line (no boss step uses live AI yet). A locked boss node opens a small note: "Pass this unit's checkpoint to unlock."
- **Analytics** (`boss_step_result`, `paywall_view`) wait for the analytics service.

Confirm or change.
