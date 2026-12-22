# Tailored plans: choices made

Issues #366 to #369 and #371. Aydin decided that onboarding answers must really change the plan (`00-decisions.md`, 2026-12-22). These details are the simplest options that fit. Confirm or change.

- **Tags live in one file**, `content/plans.json`, not in each lesson, so plans can change without touching lessons.
- **Four goals, four templates.** Three start with how the web works, in line with "system design first". "Get more out of coding agents" starts with driving an agent, because that is what the learner asked for, and system design follows early.
- **Templates stay at 13 to 24 units** out of 64, so a plan can be finished. The rest is under "More to learn". No goal is about building AI features, so those units (s58 to s62) are only there.
- **Lesson levels are a first judgment** from reading each lesson. Tune them once we see which optional lessons people open anyway and which checkpoints they fail.
- **Known lessons are optional, not hidden,** and the checkpoint is still required.
- **The app describes each change itself.** Only the short reply in the plan chat is AI text, and it is labeled as AI.
- **The chat proposes, the learner applies.** That keeps a misunderstanding from changing the plan.
- **The chat is not kept.** Leaving the screen clears it, and only the newest proposal can be applied, because older ones were made for an older plan.
- **Starting over asks first,** because it drops the learner's own edits. Other edits are saved at once and are easy to undo.
- **Signing in to an account with progress brings its plan along,** and that plan replaces one just made in onboarding, like the daily goal does. If the plan can't be read, the progress is restored anyway.
- **No Sparks for the plan AI.** It counts toward the AI rate limits (free learners: 20 live requests a day in total) and the daily spend caps. The chat keeps no history on the server.
- **The old questions** ("How often do you code with AI?", "What do you want to build?") are replaced. Learners who answered them keep the normal path until they make a plan in Profile.
- **In onboarding the AI only runs when the learner writes a note.** The answers alone already decide the plan, so nobody waits for the AI, and it works offline.
- **"Start from zero" units** come first only for learners who have built nothing.
- **Later:** suggest an earlier unit when someone struggles, and rebuild the plan from checkpoint results.
