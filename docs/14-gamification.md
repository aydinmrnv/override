# Gamification

Goal: bring people back daily without feeling manipulative. Keep it honest and calm.

## Streaks
- A day counts when the learner earns their daily XP goal (default: complete 1 lesson).
- Day boundaries use the learner's timezone (stored in profile, updated from device).
- **Streak freeze:** paid users get 2 per month automatically; free users earn 1 at 7-day and 30-day milestones. A freeze is consumed automatically on a missed day.
- **Milestones (7, 30, 100 days):** a short celebration screen and a shareable card for everyone, Sparks (+20, +50, +150, see `08-monetization.md`), and free users earn 1 streak freeze at 7 and 30 days.
- Replays count toward the daily goal and the streak.
- Quick checks (skipping a unit before the start point, `19-screens.md` S54) don't count toward the daily goal or the streak. Test outs count like any checkpoint.
- Losing a streak: gentle copy, offer to start again. No guilt-trips.

## XP
| Action | XP |
|---|---|
| Correct static exercise | 10 |
| Correct AI exercise (Spot the Bug, Code Review) | 15 |
| Prompt Duel | 10 + 2 × promptScore |
| Build Challenge pass | 30 (+10 first try) |
| Lesson complete bonus | 10 |
| Perfect lesson (no mistakes) | +10 |
| Daily Bug solved | 20 |
| Hand Fix correct (Later, not at launch) | 15 |
| Teach It Back / Spot the Bug Explain pass | 15 (partial 5) |
| Checkpoint passed (also when testing out) | 50 |
| Quick check (any result, including a skip) | 0 |
| Boss level step passed | 20 |
| Replay of a completed lesson | Half of the normal XP |
| Teach card, Code X-ray | 0 |
| Pre-generated fallback of a live exercise | Same XP as a static exercise (10) |

## Hearts (free users)
- 5 hearts. Lose 1 per wrong answer. Refill 1 every 4 hours.
- At 0 hearts: replay completed lessons (review mode: no hearts lost, half XP), wait, or upgrade. Never fully locked out of learning.
- Checkpoints, test-out attempts, and quick checks use no hearts (the 80% pass mark is the gate). Live AI exercises never cost hearts.
- Paid: unlimited.

## Skipped units
- A unit skipped by a quick check gives no XP and no Sparks. A unit skipped by testing out gives the checkpoint XP (50). Neither gives the unit complete Sparks. See `12-data-models.md`, "Unit progress status".
- Lessons in a skipped unit can still be played: the first play of a lesson is a normal lesson (full XP, hearts as usual), later plays are replays (half XP).

## Daily Bug
- One Spot the Bug item per day, same for everyone, chosen from verified pool items of moderate difficulty.
- Timed. Result shows time and percentile (computed by the backend from all solve times that day).
- **Share card** (Wordle style, no spoilers): "Override Daily Bug #42 · caught in 14s · Top 12%". Shareable image + text.
- Appears in the widget and as a notification (optional, user chosen time).
- Archive of past Daily Bugs for paid users.

## Leagues (V1.1)
- Weekly XP leagues of ~30 learners with similar activity.
- Top 5 promote, bottom 5 demote. Tiers named after code concepts (TBD, keep it tasteful).
- Opt-out available.

## Achievements (V1.1)
Small, meaningful set (no badge spam):
- First bug caught
- 7 / 30 / 100 day streak
- Unit complete (per track)
- Security spotter (catch 10 security bugs)
- Prompt pro (5 Prompt Duels with score 5)
- First build passed

## Notifications (respectful)
- Max 1 per day by default.
- Streak reminder: default 7pm local, then shifts to the learner's usual practice time (median of the last 7 active days, rounded to 15 minutes). Fires only if today's goal isn't done. Editable in Settings.
- Daily Bug available (if opted in).
- Trial ending in 2 days.
- Copy uses the app's voice, never shames: "Your streak misses you."
