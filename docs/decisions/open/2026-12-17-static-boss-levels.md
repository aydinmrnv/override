# Boss levels without recorded runs: shape and first step

Picked the simplest option where docs are silent, for the boss levels of units 6 to 9 (#89).

- **Shape:** a boss is a normal lesson with `step: "boss"`, its steps in `exercises` in order, plus `freePreviewSteps: 1`. The `steps` array in the `bossLevel` example in `12-data-models.md` predates the pivot and isn't used, so the app reads bosses with the same lesson runner.
- **Scenario card:** each boss opens with a teach card that sets the scene. It isn't a graded step, so it doesn't count toward `freePreviewSteps`: free users play the card and step 1.
- **Step types:** Build the Prompt, Pick the Better Prompt (follow-up mode) and Prompt Duel need recorded runs (#135), so for now the steps are Spot the Hallucination, Tap the Part, Sort It and Multiple Choice, all tier A. Once recorded runs exist, a step can be swapped for a Build the Prompt or follow-up item without changing the scenario.
- **Checkpoints** (`step: "checkpoint"`) use 13 new items each, never reused from lessons, and no live AI.

Confirm or change.
