# Tailored plans: choices made

Issues #366 to #369. Aydin decided that onboarding answers must really change the plan (`00-decisions.md`, 2026-12-22). These details are the simplest options that fit. Confirm or change.

- **Tags live in one file**, `content/plans.json`, not in each lesson, so plans can change without touching lessons.
- **Four goals, four templates.** Three start with how the web works, in line with "system design first". "Get more out of coding agents" starts with driving an agent, because that is what the learner asked for, and system design follows early.
- **Lesson levels are a first judgment** from reading each lesson. Tune them once we see which optional lessons people open anyway and which checkpoints they fail.
- **Known lessons are optional, not hidden,** and the checkpoint is still required.
- **The AI chooses from allowed changes and writes no text the learner sees.** The app describes each change itself, so a made-up sentence can't appear.
- **No Sparks for it.** The AI step is part of setup. It still counts toward the AI rate limits and daily spend caps.
- **The old questions** ("How often do you code with AI?", "What do you want to build?") are replaced. Learners who answered them keep the normal path until they make a plan in Profile.
- **Later:** suggest an earlier unit when someone struggles, and rebuild the plan from checkpoint results.
