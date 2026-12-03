# Roadmap

Owner works 5 to 8 hours a week. Milestones are sized for that. Build the smallest complete vertical slice first, then widen.

The launch build is a **lean MVP** (decided 2026-12-03, see `00-decisions.md`): no live AI at launch. Every exercise is static or pre-generated and verified. Live AI and Sparks follow right after launch.

## Phase 0: Validate (weeks 1 to 2, parallel with Phase 1)
- Post 10 to 15 faceless puzzle videos ("Spot the bug", "What does this print?") on TikTok, Shorts, Reels. See `16-marketing.md`.
- Simple waitlist landing page.
- Signal to continue: a few hundred waitlist signups, or posts with strong engagement and comments asking for more.
- Spend an hour each in Coddy, Mimo, and Brilliant. Write down what's annoying or missing.
- Reserve the app name in App Store Connect. Grab social handles.

## Phase 1: Foundations (weeks 1 to 3)
**M1. Project setup** (done except the backend)
- Xcode project with neutral names, `LearnKit` package, design system tokens, `Brand` constants.
- Supabase dev project: auth (Sign in with Apple + anonymous), base tables with RLS, first migration.
- Pipeline skeleton: CLI, shared schemas, Docker sandbox runner for JS.

**M2. CodeView + first exercises**
- `CodeBlock` component with syntax highlighting, tappable lines, highlight states, accessibility.
- Predict the Output and Tap the Line exercise views + pure grading + tests.

## Phase 2: Vertical slice (weeks 4 to 8)
**M3. Lesson runner**
- Lesson flow, progress header, result banner, lesson complete screen, hearts, XP.
- Loads lessons from a content pack bundled in the app.

**M4. First unit, end to end**
- Remaining static exercise views: multiple choice, fill the blank, order the steps, pick the better prompt.
- Spot the Bug and Code Review views (fixes are picked from options, no typing in v1).
- Pipeline: Python sandbox runner, Spot the Bug and Code Review generation, and a fast review tool (approve, reject, edit, keyboard shortcuts).
- Author and review Unit 1 ("Code that runs vs code that looks right").

**M5. Progress, path, and accounts**
- Home path, SwiftData progress, streaks, daily goal.
- Guest-first. Sign in with Apple to save progress; sync to Supabase.

**Checkpoint:** one unit is fully playable and feels great. Show it to 5 people. Fix what confuses them.

## Phase 3: Money and onboarding (weeks 9 to 11)
**M6. Purchases**
- StoreKit 2 products: monthly, annual with 14-day trial, founding lifetime. No Spark packs at launch.
- `/iap/verify`, App Store server notifications, entitlements, paywall screens. Paid = unlimited hearts.

**M7. Onboarding**
- Onboarding flow with the first puzzle in under 60 seconds, quick questions, notification permission, Sign in with Apple, skippable paywall.

## Phase 4: Launch content + polish (weeks 12 to 16)
**M8. Launch curriculum**
- Units 2 to 11 (see `04-curriculum.md` MVP scope), all through the pipeline and 100% reviewed.
- Git sandbox in the pipeline so Git exercises (Unit 6) are verified by running real `git` commands.
- Content pack publishing to Supabase Storage; the app downloads new and updated packs.

**M9. Daily Bug, widget, notifications**
- Daily Bug endpoint, timed puzzle, share card, Home Screen widget (streak + Daily Bug), streak and trial-ending notifications.

**M10. Design and polish**
- Final palette, app icon, AI badge.
- Accessibility pass, dark mode pass, haptics, animations, empty/error states, offline behavior.

**M11. TestFlight and App Store**
- 20 to 50 testers from the waitlist. Measure lesson completion and day-2 return. Fix the top issues.
- App Store assets: screenshots, preview video (screen recording of a real puzzle), description, privacy labels.

## Phase 5: Launch (week ~17)
- Launch week: founding lifetime ($49.99, first 500), Product Hunt, Reddit build-in-public, puzzle videos, waitlist email.

## Post-launch (V1.1)
- **Live AI:** AI backend (provider abstraction, Spark gate, append-only ledger, rate limits, cost logging, daily cap), Prompt Duel, Sparks and Spark packs.
- Code keyboard and typed fixes.
- Build Challenge, Teach It Back, Code X-ray, boss levels.
- Leagues, friends, referrals, Live Activities.
- Placement test, weak-spot review.
- More units and tracks (databases, payments, shipping).

## Later
- Story mode, Explain My Project, Confused Client, duels.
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
