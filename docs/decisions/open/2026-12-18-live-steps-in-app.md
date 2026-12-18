# Live AI steps in the app: choices where docs were silent

Picked the simplest option that fits the docs, for #209 (Teach It Back view), and reused by the Explain step (#210) and Prompt Duel (#170).

- **Definitions on device.** The app bundles a byte-for-byte copy of the backend's `live.json` as `ios/LearnApp/Resources/live-content.json`, so it can show the question, context, goal, requirement list, and model answer. A test fails if the copy drifts. When #171 moves live definitions into pipeline packs, the app reads them from packs instead.
- **Lesson refs.** A lesson's live step is `{ "kind": "live", "type": "teachItBack", "exerciseId": "...", "fallbackId": "..." }`, using the id fields in `LIVE_REF_ID_FIELDS` (`pipeline/src/pack.ts`). A ref whose definition the app doesn't have plays its fallback as a normal static exercise; a ref whose fallback is missing is skipped.
- **Mode when the step appears.** No backend configured or no session: saved version with "Saved version. No {Sparks} used." Offline (system network status): saved version with the offline note. Known balance below the cost: the out of Sparks sheet first. An unknown balance goes live and lets the backend's gate decide. `/me`'s `liveAI` flag is not read yet; a `DAILY_CAP_REACHED` reply swaps in the saved version with the "resting" note.
- **Where the note sits.** `FallbackNote` sits above the saved version's exercise, under the progress bar, instead of inside the exercise's own prompt, so every exercise view stays unchanged.
- **Result and Continue.** Live (tier B and C) results show their own result card with Continue inside the live view; the runner's result banner only shows for fixed-key answers, including a saved version.
- **XP.** Teach It Back: pass 15, partial 5, fail 0. Its saved version earns normal static XP (10) and follows its fixed key, so a wrong saved-version answer costs a heart like any static item (S28). A live partial or fail still counts as a mistake for the perfect lesson bonus.
- **"I think this was graded wrong".** There is no flag endpoint in `13-backend-api.md` yet, so the button only says "Thanks. We'll take a look." on device. Needs an endpoint (or a PostHog event) before launch.
- **Explain step (#210).** A `static` ref with `explain: true` on a Spot the Hallucination item adds the Explain step right after it, when the app has that item's Explain definition (keyed by the item's id). It is its own lesson step (one more on the progress bar), so it runs even if a Find, Diagnose, or Fix step was wrong. Its saved version is built on device as "Pick the best explanation." (the reference explanation plus up to two stored misconceptions, the right option at a stable position); the lesson ref's own fallback is not needed. Live or saved, it adds 0 XP and never costs a heart.
- **Timeout.** Live calls time out after 20 seconds and fall back with the "AI tripped" note.

Confirm or change.
