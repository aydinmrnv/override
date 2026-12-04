# Features

Priority legend: **MVP** (needed for launch), **V1.1** (first months after launch), **Later**.

Live AI ships at launch (planning round 2, 2026-12-03, see `00-decisions.md`). It replaces the earlier lean MVP plan that deferred live AI.

The app teaches software concepts for building with AI, not typing code, and adapts where each learner starts (concept-first adaptive path, 2026-12-04, see `00-decisions.md` and `04-curriculum.md`). Typing code by hand (Hand Fix and the code keyboard) moved to Later, and placement moved to launch.

## Learning

| Feature | Priority | Description |
|---|---|---|
| Learning path | MVP | Duolingo-style vertical path of the 12 launch units and their lessons (unit graph in `04-curriculum.md`). Locked/unlocked/completed/skipped states. |
| Setup questions and learner profiles | MVP | A few onboarding questions (shipped before, Git, AI tools, what you want to build) place the learner on a profile (Starter, Builder, Shipper) with a start unit, and pick a tool family for examples. Everyone gets the same lessons. Redo from Settings. See `04-curriculum.md` and `19-screens.md`. |
| Quick check (placement) | MVP | Units before the learner's start point are offered as a quick check: 5 items, no hearts, 4 of 5 correct (80%) marks the unit as skipped. This is the launch placement. |
| Lessons | MVP | 3 to 8 minute sessions of 8 to 15 exercises. Teach cards woven in before each new idea. Mix of static and AI-powered exercise types. Outlined in `18-lesson-plan.md`. |
| Static exercise types | MVP | Sort It, Pick the File, order the steps, multiple choice concept checks, pick the better prompt, predict the output, tap the line, fill the blank. See `05-exercise-types.md`. |
| Spot the Bug (AI) | MVP | Pre-generated, verified pool. Find, diagnose, fix (pick the right fix or follow-up prompt), explain (live AI graded). |
| Prompt Duel (AI, live) | MVP | Learner writes or picks a prompt, the AI builds literally, learner judges. |
| Code Review (AI) | MVP | The AI submits a pull request. Approve or reject with a reason. Pre-generated pool, no live AI. |
| Build Challenge (AI, live) | MVP | Prompt the AI to build a web page, it renders in-app, graded by real tests. |
| Teach It Back (AI, live) | MVP | Explain a concept in 1 to 2 sentences, AI grades against a rubric. |
| Confused Client (AI, live) | Later | Ask the right questions to turn a vague idea into a spec. |
| Code X-ray | MVP | Step through code line by line, watch variables change. Used where following data helps (Reading what the AI wrote). Keep or defer is open in `00-decisions.md`. |
| Tap-to-define glossary | MVP | Any underlined term opens a short definition sheet. |
| Test out | MVP | Pass a unit's checkpoint (80%) to skip any unit. |
| Replay | MVP | Replay any completed lesson for half XP. Doubles as review mode at 0 hearts (no hearts lost). |
| Weak-spot review | V1.1 | Spaced repetition generated from the learner's mistakes. |
| Boss levels | MVP | End-of-unit project: guide the AI to build a mini app, check each piece. Paid, free users get a preview. |
| Story mode | Later | You're a new hire at a fake startup. Weekly tasks, broken deploys, PRs, bug reports. |
| Explain My Project | Later | Connect GitHub or paste code, get personalized lessons from your own project. Paid. |
| Hand Fix with code keyboard | Later | Short typing exercises with a custom symbols keyboard. Moved from launch on 2026-12-04 (concepts, not coding). |
| Tool-specific lessons | Later | Different lessons per AI tool. At launch the tool family only changes examples in Git, deploying, and reading project files. |
| "Based on" source tags | MVP | Each lesson shows the standard it's based on (MDN, WCAG, OWASP...) with a link. |

## Engagement

| Feature | Priority | Description |
|---|---|---|
| Streaks | MVP | Daily streak, streak freeze (paid 2 per month, free earn at 7 and 30 days), milestone celebrations with a share card. |
| XP and daily goal | MVP | XP per exercise, daily XP goal set in onboarding. |
| Hearts | MVP | Free users lose a heart per wrong answer, refill over time. Unlimited for paid. |
| Daily Bug | MVP | One puzzle for everyone each day, timed, percentile from the backend, shareable Wordle-style result. Archive for paid users. |
| Home Screen widget | MVP | Daily Bug + streak. |
| Leagues | V1.1 | Weekly XP leagues with promotion/demotion. |
| Friends | V1.1 | Follow friends, see streaks, friend leaderboard. |
| Duels | Later | Live head-to-head Spot the Bug. |
| Live Activity | V1.1 | Streak at risk in the evening, Daily Bug timer. |
| Notifications | MVP | Streak reminders, Daily Bug, trial ending (2 days before). Respectful frequency. |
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
| School/team licenses | Later | Sold directly to organizations. |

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
