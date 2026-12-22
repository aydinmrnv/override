# Features

Priority legend: **MVP** (needed for launch), **V1.1** (first months after launch), **Later**.

Live AI ships at launch (planning round 2, 2026-12-03, see `00-decisions.md`). It replaces the earlier lean MVP plan that deferred live AI.

Updated 2026-12-17 for the pivot to teaching AI prompting and use. Exercise types and grading tiers are defined in `05-exercise-types.md`; the curriculum is in `04-curriculum.md`.

## Learning

| Feature | Priority | Description |
|---|---|---|
| Learning path | MVP | Duolingo-style vertical path of 12 launch units (10 core units plus AI for Writing and AI for Coding, see `04-curriculum.md`). Locked/unlocked/completed states. |
| Lessons | MVP | 3 to 6 minute sessions. Teach cards woven in before each new idea. Mix of static and AI-powered exercise types. Outlined in `18-lesson-plan.md` (still describes the coding-first plan). |
| Static exercise types | MVP | Multiple choice, order the steps, fill the blank, Tap the Part, Pick the Better Prompt (with follow-up mode), Build the Prompt. All tier A (fixed key). See `05-exercise-types.md`. |
| Predict What the AI Will Say | MVP | Pick what the AI will most likely do with a prompt, then see a real recorded response. Generated pool backed by recorded runs. |
| Spot the Hallucination (AI) | MVP | Pre-generated, verified pool. The AI answers from a source shown in the exercise. Find, diagnose, fix (pick the follow-up), explain (live, rubric graded). |
| Prompt Duel (AI, live) | MVP | Learner writes or builds a prompt, a literal assistant answers, stored requirement checks score the answer. Falls back to Build the Prompt. |
| Teach It Back (AI, live) | MVP | Explain an idea in 1 sentence, graded against a stored reference and rubric. |
| AI for Coding exercises | MVP | Spot the Bug, Code Review, and Predict the Output inside the AI for Coding unit only. Keys verified by running code, as before. |
| Confused Client (AI, live) | Later | Ask the right questions to turn a vague request into a clear brief. Candidate for the first update. |
| Build Challenge (AI, live) | Later | Prompt the AI to build a web page, rendered in-app, graded by real tests. Moved to Later on 2026-12-17. |
| Code X-ray | Later | Step through code line by line, watch variables change. Moved to Later on 2026-12-17. |
| Hand Fix with code keyboard | Later | Short typing exercises with a custom symbols keyboard. Moved to Later on 2026-12-17. |
| Tap-to-define glossary | MVP | Any underlined term (token, context window, hallucination) opens a short definition sheet. |
| Test out | MVP | Pass a unit's checkpoint (80%) to skip the unit. Works for every unit, inside or outside the learner's plan. |
| Tailored plan | MVP | Onboarding answers pick a template and which lessons are optional; the AI may make a few small, checked changes (decided 2026-12-22, `04-curriculum.md`). |
| Replay | MVP | Replay any completed lesson for half XP. Doubles as review mode at 0 hearts (no hearts lost). |
| Placement test | Later | Skip several units at once from one test. Tailored plans cover most of this need. |
| Weak-spot review | V1.1 | Spaced repetition generated from the learner's mistakes. |
| Boss levels | MVP | One per unit: a 3 to 5 step scenario around one real task ("Write a cover letter without inventing experience") chaining Build the Prompt, Pick the Better Prompt (follow-up mode), Spot the Hallucination, and one Prompt Duel. The AI for Coding boss chains Spot the Bug, Code Review, and Pick the Better Prompt. Paid, free users get a preview. |
| More job tracks | V1.1 | AI for Studying and AI for Research first, then more AI for Coding units. |
| Story mode | Later | You're a new hire at a fake startup. Weekly tasks, broken deploys, PRs, bug reports. (Coding-first idea; rethink for the pivot before building.) |
| Explain My Project | Later | Connect GitHub or paste code, get personalized lessons from your own project. Paid. AI for Coding only. |
| "Based on" source tags | MVP | Each lesson shows the sources it's based on (provider prompting guides, NIST, OWASP...) with a link. |

## Engagement

| Feature | Priority | Description |
|---|---|---|
| Streaks | MVP | Daily streak, streak freeze (paid 2 per month, free earn at 7 and 30 days), milestone celebrations with a share card. |
| XP and daily goal | MVP | XP per exercise, daily XP goal set in onboarding. |
| Hearts | MVP | Free users lose a heart per wrong answer, refill over time. Unlimited for paid. |
| Daily Catch | MVP | One timed item for everyone each day (was Daily Bug): rotates Spot the Hallucination and Pick the Better Prompt. Percentile from the backend, shareable Wordle-style result. Archive for paid users. |
| Home Screen widget | MVP | Daily Catch + streak. |
| Leagues | V1.1 | Weekly XP leagues with promotion/demotion. |
| Friends | V1.1 | Follow friends, see streaks, friend leaderboard. |
| Duels | Later | Live head-to-head Spot the Hallucination. |
| Live Activity | V1.1 | Streak at risk in the evening, Daily Catch timer. |
| Notifications | MVP | Streak reminders, Daily Catch, trial ending (2 days before). Respectful frequency. |
| Achievements | V1.1 | A small set of meaningful badges, not dozens. |

## Account and money

| Feature | Priority | Description |
|---|---|---|
| Sign in with Apple | MVP | Primary sign-in. Allow starting as guest, prompt to sign in to save progress. |
| Subscriptions (RevenueCat) | MVP | Monthly, annual with 14-day trial. Purchases, entitlements, and paywalls through RevenueCat. |
| Founding lifetime | MVP | Non-consumable, limited offer. |
| Sparks | MVP | Free 10 per day, paid 1,500 per month. See `08-monetization.md`. |
| Spark packs | MVP | Consumable IAP: $0.99, $2.99, $6.99. |
| Referrals | V1.1 | Invite link, both get Sparks. |
| Paywall | MVP | After onboarding (skippable) and at moments of desire (out of hearts, out of Sparks, boss levels). Shows founding lifetime spots left. |
| Early access | MVP | Paid users get new units 1 to 2 weeks before free users. |
| Account deletion | MVP | Required by Apple. Deletes the account and all server data. |
| Restore purchases | MVP | Required. |
| Certificates | Later | Paid verified certificate after finishing a track. |
| Win-back offers | V1.1 | Discount for lapsed subscribers (Apple offer codes / win-back offers). |
| School/team licenses | Later | Sold directly to organizations. Not at launch (decided 2026-12-17). |

## Platform polish

| Feature | Priority | Description |
|---|---|---|
| Dark mode | MVP | First-class. |
| Dynamic Type, VoiceOver, Reduce Motion | MVP | Full support. |
| Haptics | MVP | Correct, wrong, streak, celebrations. Toggle in settings. |
| Offline lessons | MVP | Launch units are bundled and work offline from first launch. Downloaded packs also work offline. Live AI needs network; offline, live exercises use their pre-generated fallback. |
| On-device hints | V1.1 | Foundation Models framework for rephrasing and hints when available. |
| iPad layout | Later | |
| Share extension | Later | Share code from Safari/GitHub into the app for an instant explanation. |

## Out of scope for v1
- Android, web app.
- Full IDE on phone.
- Community forums.
- Video lessons.
- Ads.
