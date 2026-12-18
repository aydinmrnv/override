# Daily Catch schedule and pool

Issue #48. Choices made to ship the endpoint:

- **Schedule is computed, not seeded.** `backend/.../_shared/content/daily-catch.json` lists the pool and day #1 (`epoch`, 2026-12-01). The backend and the app compute the same day from it, so the puzzle works offline and needs no cron. A `daily_bugs` row added ahead of time overrides a day.
- **Pool is reused lesson items.** 40 Spot the Hallucination items of difficulty 2 with exactly one made-up claim. A learner may have seen some in lessons. A separate, never-in-lessons daily pool would be better.
- **Every day is Spot the Hallucination for now.** No Pick the Better Prompt items are verified yet (they wait on recorded runs). The rotation alternates kinds as soon as `pools.prompt` has items.
- **Repeats.** 40 items repeat after 40 days, which breaks "never repeats within 12 months" (`07-content-pipeline.md`) until the pool reaches 365 items.
- **Late results.** A result is accepted for the learner's yesterday, today, or tomorrow, so offline play can post later.
- **Share text** is built in the app from `Brand`, not returned by the backend.

What would change it: a dedicated daily pool from the pipeline, or verified Pick the Better Prompt items.
