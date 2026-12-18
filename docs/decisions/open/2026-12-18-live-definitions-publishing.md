# Publishing live definitions from the pipeline

Picked the simplest option where docs are silent (issue #171).

- **Only verified definitions publish.** A definition that fails (a Prompt Duel goal without recorded runs, a missing fallback) is held out of `live.json`, and `pnpm bundle-packs` prints why. A live step whose definition is held gets a 404 from the backend, and the app plays the step's static fallback.
- **Fallback types are enforced:** Prompt Duel to Build the Prompt, Teach It Back to multiple choice, Explain to Spot the Hallucination (docs/05).
- **The old hand-written samples** (`goal_email_bullets`, `tib_u01_0001`, `sh_u05_0001`) pointed at exercises that don't exist, so they moved to `live.sample.json`, used only by backend tests. Real definitions now live in `content/live/`: `tib_u01_0001` (falls back to `mc_u01_0002`), Explain for `sth_u05_0001`, and Prompt Duel `pd_u03_0001`, which stays held until a Build the Prompt fallback `btp_u03_0001` exists and its runs are recorded.
- **Weak-prompt rule:** "each weak prompt fails at least one check in 60% or more" is measured over all runs on both pinned models together, like the reference rule.

Confirm or change.
