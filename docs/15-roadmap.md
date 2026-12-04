# Roadmap

Owner works 5 to 8 hours a week. Milestones are sized for that. Build the smallest complete vertical slice first, then widen.

The launch build includes live AI (decided 2026-12-03, planning round 2, see `00-decisions.md`): Prompt Duel, Build Challenge, Teach It Back, the Spot the Bug Explain step, Sparks and Spark packs, boss levels, and Code X-ray. This replaced the earlier lean MVP plan. Launch moves to about **week 25 to 28** (around June 2027).

On 2026-12-04 the plan pivoted to a **concept-first adaptive path** (see `00-decisions.md` and `04-curriculum.md`): the app teaches the software concepts people need to build with AI across a 12-unit graph, setup questions pick each learner's start unit, and units before it are offered as quick checks. Placement is launch scope. Typing code by hand (Hand Fix and the code keyboard) moved to Later, so M9 shrinks to Code X-ray. The adaptive work is milestone **M3b**.

Milestones are ordered so a playable vertical slice exists early (M5), live AI is added on top of it (M6 to M9), then money, onboarding, content, and polish.

## Phase 0: Validate (weeks 1 to 3, parallel with Phase 1)
- Post 10 to 15 faceless puzzle videos ("Spot the bug", "What does this print?") on TikTok, Shorts, Reels. See `16-marketing.md`.
- **Server setup:** Docker Compose on the R720xd, Cloudflare Tunnel, Cloudflare Access for admin pages. See `17-operations.md`.
- Waitlist landing page on the owner's server (static site + waitlist API, double opt-in).
- Signal to continue: a few hundred waitlist signups, or posts with strong engagement and comments asking for more.
- Spend an hour each in Coddy, Mimo, and Brilliant. Write down what's annoying or missing.
- Reserve the app name in App Store Connect. Grab social handles.

## Phase 1: Foundations (weeks 1 to 4)
**M1. Project setup** (done except the backend and CI)
- Xcode project with neutral names, `LearnKit` package, design system tokens, `Brand` constants.
- Supabase dev project: auth (Sign in with Apple + anonymous), base tables with RLS, first migration.
- Pipeline skeleton: CLI, shared schemas, Docker sandbox runner for JS.
- CI: GitHub Actions for iOS, pipeline, and backend tests.

**M2. CodeView + first exercises**
- `CodeBlock` component with syntax highlighting, tappable lines, highlight states, accessibility.
- Predict the Output and Tap the Line exercise views + pure grading + tests.

## Phase 2: Vertical slice (weeks 5 to 10)
**M3. Lesson runner**
- Lesson flow, teach cards, progress header, result banner, lesson complete screen, hearts, XP.
- Loads lessons from a content pack bundled in the app.

**M3b. Adaptive concept-first path** (issues #107 to #117)
- Docs: concept-first curriculum and unit graph, Sort It and Pick the File exercise types, setup questions, learner profiles and quick checks, and the lesson plan for the new graph.
- Path planner (pure logic in LearnKit): setup answers to learner profile and tool family, start unit, units offered as quick checks, next unit after skips, prerequisite suggestions when struggling. Unit graph fields (`prerequisites`, `skippableBy`) in unit JSON and packs.
- Sort It and Pick the File views and grading; pipeline schemas and verification for both.
- Setup questions screens and the quick check flow (5 items, no hearts, 4 of 5 correct (80%) skips the unit).
- Backend: store setup answers, profile, and skipped units.

**M4. First unit, end to end (static and pool exercises)**
- Remaining static exercise views: multiple choice, fill the blank, order the steps, pick the better prompt.
- Spot the Bug (find, diagnose, fix from options) and Code Review views.
- Pipeline: Python sandbox runner, Spot the Bug and Code Review generation, fast review tool on the server.
- Author and review Unit 1, "What the AI is actually doing" (live exercises use their pre-generated fallbacks until M7).

**M5. Progress, path, and accounts**
- Home path, SwiftData progress, streaks, daily goal, replay (half XP, review mode).
- Checkpoints (80% to pass) and test out. Skipped units (quick check or test out) shown on the path and still replayable. The path starts at the learner's start unit.
- Guest-first. Sign in with Apple to save progress; sync to Supabase. Account deletion.

**Checkpoint:** one unit is fully playable and feels great. Show it to 5 people. Fix what confuses them.

## Phase 3: Live AI (weeks 11 to 17)
**M6. AI backend and Sparks**
- Provider abstraction (Anthropic primary, fallback provider), structured output, prompt files, cost logging (`ai_calls`).
- Spark ledger (append-only), daily and monthly grants, Spark gate, rate limits, two daily cost caps (free, paid) with fallback behavior.
- Sparks in the app: balance, daily claim, out of Sparks sheet.
- Nightly backups of the Supabase database to the server.

**M7. Live AI exercises**
- Prompt Duel, Teach It Back, and the Spot the Bug Explain step, each with its pre-generated fallback.
- Pipeline: authoring and verifying fallbacks for every live exercise.

**M8. Build Challenge and boss levels**
- Locked-down WKWebView, bundled test runner and axe-core, requirement checklist.
- Pipeline: challenge definitions verified against reference good and bad pages.
- Boss levels (multi-step, paid, free preview of step 1).

**M9. Code X-ray** (shrunk 2026-12-04)
- Code X-ray player; pipeline pre-computes execution traces. Used where following data helps (Unit 4, Reading what the AI wrote). Keep or defer is open in `00-decisions.md`; if deferred, M9 is dropped.
- The code keyboard and Hand Fix moved to Later.

## Phase 4: Money and onboarding (weeks 18 to 20)
**M10. Purchases**
- RevenueCat: products in App Store Connect (monthly, annual with 14-day trial, founding lifetime, standard lifetime, 3 Spark packs), entitlement `pro`, offerings, and a RevenueCat Paywall.
- `/revenuecat/webhook` for purchase state and Spark crediting, founding spots counter.
- Paid perks: unlimited hearts, monthly Sparks, streak freezes, Daily Bug archive, early access, full boss levels.

**M11. Onboarding and analytics**
- Onboarding flow with the first puzzle in under 60 seconds, the setup questions from M3b (start unit and quick check offers), notification permission, Sign in with Apple, skippable paywall.
- PostHog events and funnels (see `17-operations.md`).

## Phase 5: Launch content + polish (weeks 21 to 26)
**M12. Launch curriculum**
- Units 2 to 12 of the unit graph (`04-curriculum.md`) following `18-lesson-plan.md`, including live exercise setups, fallbacks, quick check pools, tool family example variants (Git, deploying, reading project files), checkpoints, and boss levels, all through the pipeline and 100% reviewed.
- Git sandbox in the pipeline so Git exercises (Unit 5) are verified by running real `git` commands.
- Content pack publishing to Supabase Storage; the app downloads new and updated packs. Early access for paid users.

**M13. Daily Bug, widget, notifications**
- Daily Bug endpoint with percentile, timed puzzle, share card, archive (paid), Home Screen widget (streak + Daily Bug), streak (learned time) and trial-ending notifications, streak milestones.

**M14. Design and polish**
- Final palette, app icon, AI badge.
- Accessibility pass, dark mode pass, haptics, animations, empty/error states, offline behavior.

**M15. TestFlight and App Store**
- Xcode Cloud TestFlight builds. 20 to 50 testers from the waitlist. Measure lesson completion, day-2 return, and AI cost per user. Tune the AI caps. Fix the top issues.
- Privacy policy, terms, support page, App Privacy labels, review notes.
- App Store assets: screenshots, preview video (screen recording of a real puzzle), description.

## Phase 6: Launch (week ~27, range 25 to 28)
- Launch week: founding lifetime ($49.99, first 500), Product Hunt, Reddit build-in-public, puzzle videos, waitlist email.
- Launch checklist in `17-operations.md`.

## Post-launch (V1.1)
- Leagues, friends, referrals, achievements, Live Activities.
- Weak-spot review.
- On-device hints (Foundation Models).
- Win-back offers.
- More units and tracks (payments, AI agents and automation, code quality).

## Later
- Story mode, Explain My Project, Confused Client, duels.
- Typing code by hand: the code keyboard and Hand Fix.
- Different lessons per AI tool (tool tracks).
- Sponsored tracks, school licenses, certificates.
- iOS-with-AI track.

## Metrics to watch

| Metric | Target (early) |
|---|---|
| Onboarding completion | > 70% |
| First lesson completion | > 60% of installs |
| Day 1 retention | > 35% |
| Day 7 retention | > 15% |
| Trial start rate | > 8% of installs |
| Trial to paid | > 35% |
| Install to paid | 2 to 4% |
| AI cost per paying user | < $0.30/month |
| Crash-free sessions | > 99.5% |
