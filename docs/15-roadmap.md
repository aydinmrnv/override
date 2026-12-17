# Roadmap

Owner works 5 to 8 hours a week. Milestones are sized for that. Build the smallest complete vertical slice first, then widen.

The launch build includes live AI (decided 2026-12-03, planning round 2, see `00-decisions.md`): Prompt Duel, Teach It Back, the Spot the Hallucination Explain step, Sparks and Spark packs, and boss levels. Launch is about **week 25 to 28** (around June 2027).

**Pivot (2026-12-17):** the app mainly teaches people to prompt AI well and use it efficiently and responsibly; coding with AI is one unit (AI for Coding). Build Challenge, the code keyboard with Hand Fix, and Code X-ray moved to Later, and placement was dropped. Milestones below follow the GitHub milestones of the same name. If the June 2027 date slips, cut the AI for Coding unit to after launch before cutting a core unit.

Milestones are ordered so a playable vertical slice exists early (M5), live AI is added on top of it (M6 and M7), then money, onboarding, content, and polish.

## Phase 0: Validate (weeks 1 to 3, parallel with Phase 1)
- Post 10 to 15 faceless puzzle videos on TikTok, Shorts, Reels: **"Spot what the AI made up"** and **"Which prompt wins?"**, using real recorded model outputs, never invented ones. See `16-marketing.md`.
- **Server setup:** Docker Compose on the R720xd, Cloudflare Tunnel, Cloudflare Access for admin pages. See `17-operations.md`.
- Waitlist landing page on the owner's server (static site + waitlist API, double opt-in).
- Signal to continue: a few hundred waitlist signups, or posts with strong engagement and comments asking for more.
- Competitor teardown: spend an hour each in Iro AI, Unrot, and Learn AI by Sololearn. Write down what's annoying or missing.
- Reserve the app name in App Store Connect. Grab social handles.

## Phase 1: Foundations (weeks 1 to 4)
**M1. Project setup** (done except the backend and CI)
- Xcode project with neutral names, `LearnKit` package, design system tokens, `Brand` constants.
- Supabase dev project: auth (Sign in with Apple + anonymous), base tables with RLS, first migration.
- Pipeline skeleton: CLI, shared schemas, Docker sandbox runner for JS (used by AI for Coding).
- CI: GitHub Actions for iOS, pipeline, and backend tests.

**M2. Text and code blocks + first exercises**
- `TextBlock` and `CodeBlock` components: prompts, AI answers, sources, and code, with tappable spans (sentences, phrases, or lines), highlight states, and accessibility.
- Content models, pure grading, and the first exercise views (Multiple Choice, Tap the Part) + tests.

## Phase 2: Vertical slice (weeks 5 to 10)
**M3. Lesson runner**
- Lesson flow, teach cards, progress header, result banner, lesson complete screen, hearts, XP.
- Loads lessons from a content pack bundled in the app.

**M3b. Pivot docs and new exercise types**
- Bring every doc in line with the pivot (brand, features, gamification, marketing, AI system, pipeline, roadmap, screens, data models, lesson plan, `CLAUDE.md`).
- `Brand` constants for the new tagline and the Daily Catch name.
- Pipeline schemas and verification for the new types; Sort It view and grading.

**M4. First unit, end to end (static and pool exercises)**
- Remaining static exercise views: multiple choice, fill the blank, order the steps, Pick the Better Prompt (with follow-up mode), Build the Prompt, Predict What the AI Will Say, Tap the Part.
- Spot the Hallucination (find, diagnose, fix) view and grading; the "AI said this" badge (placeholder).
- Pipeline: recorded-runs runner (pinned models, Batch API, run records), Spot the Hallucination generation, fast review tool on the server.
- Author and review Unit 1, What the AI is actually doing (live exercises use their pre-generated fallbacks until M7).

**M5. Progress, path, and accounts**
- Home path, SwiftData progress, streaks, daily goal, replay (half XP, review mode).
- Checkpoints (80% to pass) and test out.
- Guest-first. Sign in with Apple to save progress; sync to Supabase. Account deletion.

**Checkpoint:** one unit is fully playable and feels great. Show it to 5 people. Fix what confuses them.

## Phase 3: Live AI (weeks 11 to 17)
**M6. AI backend and Sparks**
- Provider abstraction (Anthropic primary, fallback provider), structured output, prompt files, cost logging (`ai_calls`).
- Spark ledger (append-only), daily and monthly grants, Spark gate, rate limits, two daily cost caps (free, paid) with fallback behavior.
- Sparks in the app: balance, daily claim, out of Sparks sheet.
- Nightly backups of the Supabase database to the server.

**M7. Live AI exercises**
- Prompt Duel (endpoint, requirement checks, advisory prompt score), Teach It Back, and the Spot the Hallucination Explain step, each with its pre-generated fallback.
- Pipeline: fallbacks authored from recorded runs for every live exercise.

**M8. Boss levels**
- Boss level runner: multi-step scenarios (Build the Prompt, Pick the Better Prompt in follow-up mode, Spot the Hallucination, one Prompt Duel), paid, free preview of step 1. The AI for Coding boss chains Spot the Bug, Code Review, and Pick the Better Prompt.
- Build Challenge moved to Later (2026-12-17).

**M9. Removed** (2026-12-17). The code keyboard, Hand Fix, and Code X-ray moved to Later.

## Phase 4: Money and onboarding (weeks 18 to 20)
**M10. Purchases**
- RevenueCat: products in App Store Connect (monthly, annual with 14-day trial, founding lifetime, standard lifetime, 3 Spark packs), entitlement `pro`, offerings, and a RevenueCat Paywall.
- `/revenuecat/webhook` for purchase state and Spark crediting, founding spots counter.
- Paid perks: unlimited hearts, monthly Sparks, streak freezes, Daily Catch archive, early access, full boss levels.

**M11. Onboarding and analytics**
- Onboarding flow with the first prompting puzzle in under 60 seconds, 2 or 3 quick questions about how often and what for the learner uses AI (they personalize copy and analytics, not the path), notification permission, Sign in with Apple, skippable paywall.
- PostHog events and funnels (see `17-operations.md`).

## Phase 5: Launch content + polish (weeks 21 to 26)
**M12. Launch curriculum**
- Units 2 to 12 of the launch path in `04-curriculum.md` (10 core units plus AI for Writing and AI for Coding), including live exercise setups, fallbacks, checkpoints, and boss levels, all through the pipeline and 100% reviewed. `18-lesson-plan.md` gets rewritten for this path first.
- Code Review view and grading for the AI for Coding unit.
- Content pack publishing to Supabase Storage; the app downloads new and updated packs. Early access for paid users.

**M13. Daily Catch, widget, notifications**
- Daily Catch endpoint with percentile, timed puzzle (rotating Spot the Hallucination and Pick the Better Prompt), share card, archive (paid), Home Screen widget (streak + Daily Catch), streak (learned time) and trial-ending notifications, streak milestones.

**M14. Design and polish**
- Final palette, app icon, AI badge.
- Accessibility pass, dark mode pass, haptics, animations, empty/error states, offline behavior.

**M15. TestFlight and App Store**
- Xcode Cloud TestFlight builds. 20 to 50 testers from the waitlist. Measure lesson completion, day-2 return, trial conversion, and AI cost per user. Tune the AI caps. Revisit the price with conversion data. Fix the top issues.
- Privacy policy, terms, support page, App Privacy labels, review notes.
- App Store assets: screenshots, preview video (screen recording of a real puzzle), description.

## Phase 6: Launch (week ~27, range 25 to 28)
- Launch week: founding lifetime ($49.99, first 500), Product Hunt, Reddit build-in-public, puzzle videos, the Daily Catch as the shareable hook, waitlist email.
- Launch checklist in `17-operations.md`.

## Post-launch (V1.1)
- AI for Studying and AI for Research units first, then more AI for Coding units (Git, debugging, security), prompt injection and agents in depth.
- Leagues, friends, referrals, achievements, Live Activities.
- Weak-spot review.
- On-device hints (Foundation Models).
- Win-back offers.

## Later
- Build Challenge, code keyboard with Hand Fix, Code X-ray (moved out of launch 2026-12-17).
- Placement test (skip several units at once).
- Confused Client, Story mode, Explain My Project, duels.
- Sponsored tracks, school and team licenses, certificates.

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
