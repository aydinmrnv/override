# Gamification

Goal: bring people back daily without feeling manipulative. Keep it honest and calm.

## Streaks
- A day counts when the learner earns their daily XP goal (default: complete 1 lesson).
- Day boundaries use the learner's timezone (stored in profile, updated from device).
- **Streak freeze:** paid users get 2 per month automatically; free users earn 1 at 7-day and 30-day milestones. A freeze is consumed automatically on a missed day.
- **Milestones (7, 30, 100 days):** a short celebration screen and a shareable card for everyone, Sparks (+20, +50, +150, see `08-monetization.md`), and free users earn 1 streak freeze at 7 and 30 days.
- Replays count toward the daily goal and the streak.
- Losing a streak: gentle copy, offer to start again. No guilt-trips.

## XP
| Action | XP |
|---|---|
| Correct static exercise (tier A: multiple choice, Sort It, Tap the Part, Pick the Better Prompt, Build the Prompt, Predict What the AI Will Say, and the rest) | 10 |
| Correct pool AI exercise (Spot the Hallucination; Spot the Bug and Code Review in AI for Coding) | 15 |
| Prompt Duel | 10 + 2 × requirements passed (max 20) |
| Lesson complete bonus | 10 |
| Perfect lesson (no mistakes) | +10 |
| Daily Catch solved | 20 |
| Teach It Back / Spot the Hallucination Explain pass | 15 (partial 5) |
| Checkpoint passed | 50 |
| Boss level step passed | 20 |
| Replay of a completed lesson | Half of the normal XP |
| Teach card | 0 |
| Pre-generated fallback of a live exercise | Same XP as a static exercise (10) |

Prompt Duel XP used to scale with the prompt score. Since 2026-12-17 the prompt score (tier C) is advisory and XP scales with the stored requirement checks (tier B) instead, as `05-exercise-types.md` says. The cap of 20 assumes at most 5 requirements per duel (assumption, logged in `00-decisions.md`).

## Hearts (free users)
- 5 hearts. Refill 1 every 4 hours.
- **Only a wrong tier A answer costs a heart** (a fixed key: option, span, group, sequence, or chip set). Decided 2026-12-17.
- Tier B and C results never cost a heart, because live output can vary: Prompt Duel, Teach It Back, and Spot the Hallucination Explain give XP only. Pre-generated fallbacks of those exercises follow the fallback's own tier.
- At 0 hearts: replay completed lessons (review mode: no hearts lost, half XP), wait, or upgrade. Never fully locked out of learning.
- Checkpoints and test-out attempts use no hearts (the 80% pass mark is the gate).
- Paid: unlimited.

## Daily Catch (was Daily Bug)
- One timed item per day, the same for everyone. Name from `Brand.dailyPuzzleName`.
- **Rotation:** alternates Spot the Hallucination and Pick the Better Prompt, chosen from verified pool items of moderate difficulty. Spot the Bug joins once a week for coders later (not at launch).
- Timed. Result shows time and percentile (computed by the backend from all solve times that day).
- **Share card** (Wordle style, no spoilers): "{appName} Daily Catch #42 · caught in 14s · Top 12%". Shareable image + text.
- Appears in the widget and as a notification (optional, user chosen time).
- Archive of past Daily Catches for paid users.
- Internal names (`daily_bugs` table, `/daily-bug` endpoints, `DailyBug` feature folder) are unchanged for now; renaming them is a code task, not a copy change.

## Leagues (V1.1)
- Weekly XP leagues of ~30 learners with similar activity.
- Top 5 promote, bottom 5 demote. Tier names TBD (keep it tasteful).
- Opt-out available.

## Achievements (V1.1)
Small, meaningful set (no badge spam):
- First hallucination caught
- 7 / 30 / 100 day streak
- Unit complete (per track)
- Privacy pro (finish the What not to paste unit with no mistakes)
- Prompt pro (5 Prompt Duels with every requirement passed)
- First job track finished

## Notifications (respectful)
- Max 1 per day by default.
- Streak reminder: default 7pm local, then shifts to the learner's usual practice time (median of the last 7 active days, rounded to 15 minutes). Fires only if today's goal isn't done. Editable in Settings.
- Daily Catch available (if opted in).
- Trial ending in 2 days.
- Copy uses the app's voice, never shames: "Your streak misses you."
