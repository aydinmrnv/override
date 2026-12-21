# Daily Catch schedule and pool

Issue #48. Choices made to ship the endpoint:

- **Schedule is computed, not seeded.** `backend/.../_shared/content/daily-catch.json` lists the pool and day #1 (`epoch`, 2026-12-01). The backend and the app compute the same day from it, so the puzzle works offline and needs no cron. A `daily_bugs` row added ahead of time overrides a day.
- **Pool is its own set (2026-12-21).** 41 Spot the Hallucination items about software work (logs, diffs, tables, designs), each with exactly one made-up claim. They are never used in lessons.
- **Every day is Spot the Hallucination for now.** No Pick the Better Prompt items are verified yet (they wait on recorded runs). The rotation alternates kinds as soon as `pools.prompt` has items.
- **Repeats.** 41 items repeat after 41 days, which breaks "never repeats within 12 months" (`07-content-pipeline.md`) until the pool reaches 365 items.
- **Late results.** A result is accepted for the learner's yesterday, today, or tomorrow, so offline play can post later.
- **Share text** is built in the app from `Brand`, not returned by the backend.

What would change it: a bigger daily pool, or verified Pick the Better Prompt items.
