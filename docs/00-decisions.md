# Decisions and open questions

A running log. Update it whenever something is decided or a new question comes up.

## Decided

### Pivot: teach AI prompting and use (2026-12-17)

Decided by Aydin. This **replaces the product focus** in the Product and Lean MVP sections below where they disagree.

- **What:** The app mainly teaches people to prompt AI well and use it efficiently and responsibly. Coding with AI is one track (AI for Coding), not the core.
- **Kept:** the Duolingo format (short daily lessons, streaks, XP, hearts, tap-first), "the AI is the exercise", the tech stack (SwiftUI on iOS 26, Supabase, RevenueCat, TypeScript pipeline), pricing, Sparks, and the operations plan.
- **Grading:** deterministic or a fixed, stored rubric. A live AI response never decides alone whether a learner is right. Three tiers (fixed key, fixed checks on live output, fixed rubric) are defined in `05-exercise-types.md`.
- **Curriculum (confirmed 2026-12-17, see Pivot follow-ups):** 7 tracks (How AI models work, Writing clear prompts, Context and follow-ups, Checking AI output, Using AI efficiently, Using AI responsibly, AI for specific jobs). Old Track 2 "How AI writes code" is generalized and becomes the core. The coding tracks shrink to one AI for Coding track. Proposed launch path: 12 units. See `04-curriculum.md`.
- **Exercise types (confirmed 2026-12-17):** keep Pick the Better Prompt (plus a follow-up mode), Prompt Duel, and Teach It Back. Spot the Bug becomes Spot the Hallucination (Spot the Bug stays as its code variant in AI for Coding). New: Predict What the AI Will Say, Build the Prompt, Tap the Part (generalized Tap the Line), Sort It (from issue #108).
- **Docs updated so far:** `01-product-vision.md`, `02-brand.md`, `03-features.md`, `04-curriculum.md`, `05-exercise-types.md`, `06-ai-system.md`, `07-content-pipeline.md`, `08-monetization.md`, `09-architecture.md`, `12-data-models.md`, `14-gamification.md`, `15-roadmap.md`, `16-marketing.md`, `18-lesson-plan.md`, `19-screens.md`, `CLAUDE.md`, this file, and the README pitch. **Not yet updated** (they still describe the coding-first app): `10-ios-app.md`, `13-backend-api.md`, and `17-operations.md`. Where they disagree with the pivot, the pivot wins.

### Pivot follow-ups (2026-12-17)

Aydin gave a standing go-ahead to decide these and build ("this is your project, don't even ask me"). Each was an open question in PR #129; the recommendation was taken. Change any of them by editing this section.

- **Launch path:** 12 units: 10 core units plus AI for Writing and AI for Coding. AI for Studying and AI for Research are the first post-launch units. If the June 2027 date slips, cut AI for Coding to after launch before cutting a core unit.
- **Recorded runs:** two pinned models: the app's live model (cheapest current Claude Haiku) and one current small model from a second provider (default: Gemini Flash tier). 5 runs each per prompt at default temperature. Thresholds as in `05-exercise-types.md` (Pick the Better Prompt and Build the Prompt: key passes 80% or more, others 40% or less; Predict What the AI Will Say: key 70% or more on every pinned model, distractors 10% or less; Prompt Duel: reference prompt passes all checks 80% or more). Re-run every model-dependent item when a pinned model is retired or replaced, and at least every 6 months. Recorded runs go through the Batch API to keep cost down.
- **Hearts:** only tier A (fixed key) answers can cost a heart. Prompt Duel, Teach It Back, and Explain steps give XP and never cost a heart.
- **Later:** Hand Fix, the code keyboard, Code X-ray, and Build Challenge move to Later. The AI for Coding boss level chains Spot the Bug, Code Review, and Pick the Better Prompt instead.
- **Placement:** no learner profiles or setup-driven placement at launch (M3b is dropped). "Test out" through each unit checkpoint is the only skip. Onboarding still asks 2 or 3 short questions (how often you use AI, what for) to personalize copy and analytics, not the path.
- **Store listing:** App Store name `Override: Get Better at AI` (26 characters), subtitle `Prompt smarter in 5 min a day` (29 characters), `Brand.tagline` "Get better answers from AI". The working name "Override" stays until the name check (issue #10).
- **Daily puzzle:** Daily Bug becomes **Daily Catch**: one timed item a day, rotating Spot the Hallucination and Pick the Better Prompt (and Spot the Bug once a week for coders later). Percentile, share card, archive (paid), and widget stay as designed.
- **Audience:** primary is everyday AI users (weekly users at work) and students 13+. Vibe coders are secondary (AI for Coding). Age rule stays 13+. No school or team plans at launch.
- **Tool names:** lessons are tool-neutral. ChatGPT, Claude, Gemini, and Copilot appear only as examples in content, never as brand strings in code, and no lesson depends on one vendor's buttons or menus.
- **Phase 0 videos:** switch to "Spot what the AI made up" and "Which prompt wins?" using real recorded outputs.
- **Price:** unchanged ($4.99/month, $29.99/year, founding lifetime $49.99). It undercuts every AI-skills competitor found (most charge $9.99/month or weekly plans), which is the positioning. Revisit after TestFlight conversion data.

### Product
- **What** (superseded by the 2026-12-17 pivot above): A Duolingo-style iOS app that teaches coding with AI, focused on understanding over syntax.
- **Core differentiator:** The AI is part of the exercise (spot its bug, judge its output, review its work, direct it to build), not a chatbot on the side.
- **Learning rhythm:** Every unit combines hand coding and AI-assisted coding: learn by hand, direct the AI, check the AI, fix by hand.
- **Interaction model:** Tap-first. v1 has no typing: fixes are chosen from options. Short typed fixes with a custom code keyboard come after launch.
- **Correctness:** Content is grounded in real standards and verified by executing code. Never trust AI output as the answer key without verification.

### Platform
- **Native iOS only, 100% SwiftUI.** Minimum iOS 26.
- **Backend:** Supabase (Postgres, Auth, Storage, Edge Functions).
- **AI:** Provider-agnostic backend interface. Default live model is the cheapest current Claude Haiku. Fallback provider (for example Gemini) allowed. Content generation uses a stronger model through the Batch API.
- **AI budget:** Owner has $100/month in Claude API credits through the Claude Max plan. Treat it as a monthly ceiling. Verify terms (rollover, commercial use) in the Claude Console.

### Brand
- **Working name:** Override (renamed from Ducky on 2026-12-03).
- **No mascot.** The duck was dropped. The AI is presented as "the AI" with its own voice (teacher mode and confident mode). See `02-brand.md`.
- **The name must stay easy to change.** Bundle ID and internal names are neutral. See `02-brand.md`.

### Business
- **Pricing:** $4.99/month, $29.99/year. 14-day free trial on the annual plan.
- **Founding lifetime:** $49.99, limited to the first 500 buyers or launch week. Standard lifetime after: $89.99.
- **Generous free plan:** All lessons free, limited only by hearts. Sparks (and their daily limit) arrive with live AI after launch.
- **Sparks:** In-app currency for live AI exercises. Earned (daily, streaks, referrals) or bought (consumable IAP). Not in the launch build (see Lean MVP).
- **Apple Small Business Program:** Enrolled (15% commission).
- **Goal:** $10k in year 1 (about 400 paying users).

### Lean MVP (planning interview, 2026-12-03)

Audience, end goal, languages, and curriculum below are superseded by the 2026-12-17 pivot. Accounts, content delivery, and planning still stand.

- **Audience:** Vibe coders: people already building with AI tools who feel lost when the code breaks.
- **End goal:** Ship your own small app with AI, and understand (read, judge, fix) what the AI wrote.
- **Languages:** The app teaches concepts and working with AI, not a language. Each exercise uses the language that fits: JavaScript and HTML/CSS for web topics, Python for scripts and data. No language picker. Exercise answers are verified in the pipeline (Docker), so Python needs no on-device runtime.
- **Scope** (live AI part superseded by planning round 2 below): A lean MVP ships first. In: learning path, lessons, Predict the Output, Tap the Line, Spot the Bug, Code Review, Pick the better prompt, multiple choice, fill the blank, order the steps (all pre-generated or static, no live AI), streaks, XP, daily goal, hearts, notifications, Daily Bug, Home Screen widget, subscription and founding lifetime. Out until after launch: live AI (Prompt Duel, Build Challenge, Teach It Back), Sparks and Spark packs, the AI backend, typed fixes and the code keyboard.
- **Money at launch** (superseded by planning round 2 below): Hearts plus subscription. Free: every lesson, 5 hearts, 1 heart refills every 4 hours. Paid (monthly, annual with trial, founding lifetime): unlimited hearts. See `08-monetization.md`.
- **Curriculum:** 11 units at launch, AI-first with basics woven in, each grounded in trusted course syllabi. Unit 6 teaches Git, including branches and pull requests (added 2026-12-03). The unit list is in `04-curriculum.md`.
- **Content review:** 100% owner review, made fast by a review tool in the pipeline (approve, reject, edit, keyboard shortcuts).
- **Accounts and backend:** Guest-first. Sign in with Apple to save and sync progress through Supabase. The backend also serves content packs and verifies purchases.
- **Content delivery:** Launch units are bundled in the app (works offline from first launch). New units and fixes download as versioned packs from Supabase Storage.
- **App Store name:** `Override: Code with AI` (22 characters).
- **The AI's look:** A small "AI" badge with an "AI wrote this" label next to AI-written code. Teacher and confident modes differ by copy tone and a subtle badge change. No avatar.
- **Visual design:** Placeholder colors while building. Palette, app icon, and AI badge get one design issue, done before the polish milestone.
- **Planning:** GitHub milestones with small issues (one sitting each), labels by area, and a GitHub Project board. Launch and marketing tasks live there too, under a `launch` label.

### Full launch scope (planning round 2, 2026-12-03)

This round **replaces the "no live AI at launch" part of the Lean MVP** above. Everything else in the Lean MVP section still stands.

- **Live AI at launch:** Prompt Duel, Build Challenge, Teach It Back, and the Spot the Bug Explain step all ship at launch. The AI backend (provider abstraction, Spark gate, append-only ledger, rate limits, cost logging) is launch scope.
- **More at launch:** Boss levels (paid, free users get a preview), the code keyboard with typed fixes (Hand Fix), and Code X-ray.
- **Sparks at launch, as designed in `08-monetization.md`:** free 10 per day, paid 1,500 per month (rolls over up to 1 month), Spark packs at $0.99 / $2.99 / $6.99. Prompt Duel 1, Teach It Back 1, Spot the Bug Explain 1, Build Challenge 3 per attempt. Hearts stay (5, 1 refills every 4 hours).
- **AI spend caps (two global daily caps):** free users share one cap, paid users have a separate, higher cap. When the free cap is hit, free users get the exercise's pre-generated fallback (no Spark charged). Paid users keep live AI until the paid cap. Defaults: free $1.25/day, paid $2.00/day (about $97/month worst case, inside the $100 budget). Every live exercise ships with a pre-generated fallback.
- **Paid perks at launch:** unlimited hearts, monthly Sparks, 2 streak freezes per month, Daily Bug archive, early access to new units (1 to 2 weeks before free), full boss levels.
- **Streak milestones (7, 30, 100 days):** a celebration screen and a share card for everyone, Sparks as designed (+20, +50, +150), and free users earn 1 streak freeze at 7 and 30 days.
- **Lessons:** teach cards are woven into lessons (a short teach card before each new idea, anywhere in a lesson, not only at the start).
- **Path:** lessons unlock in order. Any unit can be skipped by passing its checkpoint ("test out").
- **Replay:** any completed lesson can be replayed for half XP. Replays count toward the daily goal and streak. Replay is also the review mode at 0 hearts (no hearts lost while replaying).
- **Checkpoint:** 12 to 15 mixed questions from the whole unit, pass at 80% correct, retry any time.
- **Daily Bug:** percentile ("Top 12%") computed by the backend from everyone's solve times.
- **Streak reminder:** default 7pm local, then shifts to the learner's usual practice time. Fires only if today's goal isn't done. Editable in Settings.
- **Timeline:** launch moves to about week 25 to 28 (around June 2027 at 5 to 8 hours a week). One launch with everything above.
- **Language:** English only at launch. All strings in the String Catalog.

### Operations (planning round 2, 2026-12-03)
- **Hosting (hybrid):** the owner's Dell R720xd (256 GB RAM, at home), reached through a **Cloudflare Tunnel** (no open router ports, home IP hidden, free TLS), runs: the website (landing page, waitlist, `/privacy`, `/terms`, `/support`), waitlist storage, the content pipeline and review tool, the Docker sandboxes, and nightly backups of the Supabase database. **Supabase cloud** runs everything the app needs to be up: auth, database, Edge Functions (AI, IAP, Daily Bug, sync), and content pack storage. The app never depends on the home server being online.
- **Analytics:** PostHog Cloud (free tier, 1M events/month). Anonymous ids only, no personal data in events. Event list in `17-operations.md`.
- **Crashes:** Apple only (Xcode Organizer and MetricKit). No crash SDK.
- **CI:** GitHub Actions builds the app and runs Swift Testing, pipeline tests, and backend tests on every PR. Xcode Cloud builds and uploads TestFlight builds.
- **Website stats:** only the founding lifetime count is public ("312 of 500 founding spots left"), on the website and the paywall.
- **Domain:** bought after the name check (issue #10). Until then the site runs on a temporary hostname.
- **Age:** 13+ (no accounts for under-13s).

### Purchases (2026-12-03)
- **RevenueCat** handles all purchases: subscriptions, lifetime, and Spark packs. Free up to $2,500 monthly tracked revenue, then 1% (a strong founding launch month could cost about $250).
- **Paywall:** a RevenueCat Paywall, editable from the dashboard and A/B testable with Experiments. The Spark store stays custom SwiftUI.
- **App user id:** the Supabase user id (guests included).
- **Server truth:** RevenueCat webhooks to `/revenuecat/webhook` record purchases and credit Sparks. The app never credits Sparks.

### Technical conventions
- **Predict the Output and errors:** Code that throws before printing anything has the answer `Error`. Code that prints and then throws fails verification.
- **Pipeline command:** The pnpm script is renamed to `content` (`pnpm content verify ...`) because pnpm 12 has a built-in `pipeline` command.
- **LearnKit modules:** Keep `Brand`, `DesignSystem`, `Models`, `Grading` as separate products (the widget links only `Brand` and `DesignSystem`).
- **Haptics:** On by default, toggle in Profile > Settings.

### Design
- "Linear meets Duolingo": clean, grown-up, playful in small doses. Dark mode first-class. The exercise (prompt, AI output, or code) is the hero of every lesson screen.
- Palette, app icon, and AI badge (2026-12-17, issue #52): cobalt accent (`#2B4BDB` light, `#7F9BFF` dark), amber `celebration`, "open loop" app icon, ink AI badge with a dashed outline for confident mode and no badge for teacher mode. Details in `11-design.md`; contrast checked in CI.

## Open questions

1. **Supabase plan at launch.** The free tier pauses inactive projects and has no daily backups. Nightly `pg_dump` to the R720xd covers backups. Decide before launch whether to move prod to Pro ($25/month).
2. **Lifetime users and Sparks.** Lifetime users get the same monthly Spark allowance as subscribers once Sparks exist. Confirm before live AI ships.
3. **Name availability.** Check App Store, trademark, and domain availability for "Override" and reserve the App Store name early.
4. **Visual design.** Resolved 2026-12-17 (issue #52), see Resolved questions and item 26.
5. **Tab icons (M1 placeholders).** Learn uses `point.topleft.down.to.point.bottomright.curvepath.fill`, Daily uses `ladybug.fill`, Profile uses `person.crop.circle.fill`. Confirm or replace with custom symbols.
6. **AI cap tuning.** The free ($1.25/day) and paid ($2.00/day) caps are first guesses. Tune them from real `ai_calls` data during TestFlight.
7. **Legal text.** Privacy policy and terms are drafted from templates. Decide whether to pay for a legal review before launch.
8. **Out of Sparks on a pool item.** Pool items have no fallback, so `19-screens.md` lets a free learner skip the item (no XP, no heart lost). Confirm, or pick another behavior.
9. **Lesson plan assumptions.** `18-lesson-plan.md` ends with 13 assumptions (6 lessons per unit, new bug tags, Build Challenge fix mode and `fetch` stub, boss pass rule, checkpoint rounding, and more). Confirm or change them before authoring Unit 1.
10. **Screen spec assumptions.** `19-screens.md` Part 4 lists 36 choices made to finish the spec. The ones that matter most: the paid plan is called "{appName} Pro" in copy (needs `Brand.paidPlanName`), boss levels never gate progress, quitting a lesson loses its progress, Daily Bug notification at 9:00 local on top of the once-a-day streak reminder, signing in to an Apple ID with existing progress merges it. Confirm or change.
11. **Android.** Not planned for v1.
12. **Web version.** Not planned for v1. Revisit for school licenses.
13. **Backend schema choices (issue #2).** `GET /me` shape is in `13-backend-api.md` (nested `profile`, `streak`, `xp`, `entitlement`, `sparks`). `entitlements.plan` is `free`, `subscription`, or `lifetime`. Learners can only read their own rows; every write (profile included) goes through Edge Functions. `daily_bugs` and `content_packs` are not readable directly (only through endpoints). `purchases` and `ai_calls` keep rows with `user_id` set to null after account deletion (anonymized records, correct daily caps). `unit_progress` was created too (in `12-data-models.md`, not in the issue list). Progress tables carry a `client_event_id` for idempotent sync. Edge Functions verify the JWT themselves (`verify_jwt = false`) so every error uses the standard format. Confirm or change.
14. **CI choices (issue #62).** One workflow (`.github/workflows/ci.yml`) with a `changes` job: area jobs are skipped (which counts as passing) when their folders did not change, and any change under `.github/` runs every job. The `ios` job uses the `macos-26` runner and the iPhone 17 Pro simulator, with signing off. The `web` link check covers relative links only (external links are not fetched, to keep CI stable). The em dash scan also runs on iOS string catalogs. pnpm 12 fails install when a dependency's build script is not approved, so CI passes `--config.strict-dep-builds=false` for esbuild; approving esbuild in the pipeline's pnpm config would let CI drop that flag. Confirm or change.
15. **Pivot doc assumptions (issue #131).** Made while updating brand, features, gamification, marketing, and monetization: Prompt Duel XP is 10 + 2 per requirement passed (max 20, at most 5 requirements per duel), replacing the prompt-score formula; the AI badge says "AI said this" for text and keeps "AI wrote this" for code; `Brand.dailyPuzzleName` ("Daily Catch") is added so the puzzle name is changeable; internal `daily_bug` names stay until a code rename; V1.1 achievements are reworded for prompting (first hallucination caught, privacy pro, first job track finished); marketing channels add student communities and LinkedIn; no AI product names in App Store keywords. Confirm or change.
16. **AI system and pipeline assumptions (issue #132).** The live pool fallback (Haiku generating a new item when a pool runs out) is removed, because a Spot the Hallucination key must be reviewed; exhausted pools repeat seen items oldest first. Prompt Duel is two live calls (literal assistant answer, then an advisory prompt score) for 1 Spark. Prompt score = 1 + rubric items present, capped at 5. Requirement check kinds: word count, bullet count, sentence count, includes all, excludes all, format. Exercise sources max 1,500 characters. Cited facts must have been checked within 12 months at publish. A lint rule flags "always" and "never" in model-behavior explanations. The Daily Catch never repeats an item within 12 months. Run records stay in the pipeline (`records/`) and are not shipped. Confirm or change.
17. **Roadmap and screens assumptions (issue #133).** Screens keep their numbers (S1 to S53) and add S54 Build the Prompt, S55 Predict What the AI Will Say, S56 Sort It; Hand Fix, Code X-ray, and Build Challenge screens move to an appendix. New components: `TextBlock`, `ChatBubble`, `SlotCard`, `RecordedOutputCard`. Onboarding asks how often and what for the learner uses AI; the answer changes example wording only. The Daily Catch on Pick the Better Prompt days is one try. Recorded outputs show the model family and month, never a vendor name. `19-screens.md` Part 4 items 37 to 40 list the rest. Confirm or change.
18. **CodeBlock choices (M2, issue #3).** Picked the simplest option where docs are silent: line indices are zero-based in the API (like `bugLines`), one-based on screen and in VoiceOver. Tapping a filled blank clears it. Highlights have no on-screen reason text (the result banner explains). Python and other languages render as plain text until they get a tokenizer. Highlight icons: warning triangle (bug), checkmark (fixed), play arrow (current). Row height is 44pt only in interactive modes (tappable lines, blanks). CodeBlock strings live in a DesignSystem String Catalog, and its haptic reads the same `settings.hapticsEnabled` toggle. Confirm or change.
19. **Content models and first exercises (M2, issue #4).** Picked the simplest option where docs are silent: the app bundles `content/units`, `content/lessons`, and `content/exercises` as Xcode folder references, so `content/` stays the single source. Added `Unit.bossLessonId` and an optional `Lesson.basedOn` (both from `18-lesson-plan.md`, not yet in `12-data-models.md`). `u01-l01` holds only the 6 sample items (4 Predict the Output, 2 Tap the Line) until teach cards, Code X-ray, Order the Steps, and Spot the Bug exist. Tap the Line allows multi-select only when `answerLines` has more than one line. Tap the Line results reuse CodeBlock's `fixed` and `bug` highlights, so VoiceOver says "Fixed" and "Bug" (a `correct` / `incorrect` highlight kind may read better). View names follow the issue (`PredictOutputExerciseView`, `TapTheLineExerciseView`) rather than `19-screens.md` (`PredictOutputView`, `TapTheLineView`). Unknown or not yet playable exercise types are skipped with a logged warning. Confirm or change.
20. **Lesson runner (M3, issue #15).** Issue #15 asks for a retry queue for wrong answers, but `19-screens.md` S13 says wrong answers are not re-queued at launch. `LessonSession` (the name in S13; the issue says `LessonRunner`) supports the queue (each wrong answer comes back once at the end) but it is off by default. Until #16 and #18 land, hearts are a simple count in the session (start value passed in, 1 lost per wrong answer in `.lesson` mode only), 0 hearts ends the lesson with a plain "Out of hearts" state instead of `OutOfHeartsSheet`, and the last step shows a plain "Lesson complete" state instead of `LessonCompleteView`. The banner has no XP chip, no "Based on" link, and no AI reaction line yet, and "Explain differently" shows only when the item has `altExplanation` (no on-device model yet). Titles rotate by answer count. The banner scrolls at the largest text sizes so Continue stays reachable. Until the path nodes exist, a "Start lesson" toolbar button on Learn opens `u01-l01`. Confirm or change.
21. **Bundled content packs (M3, issue #17).** Picked the simplest option where docs are silent: one pack per unit (`pack-u01.json`: `formatVersion`, `unitId`, `version`, `tracks`, `units`, `lessons`, `exercises`) plus `content-manifest.json` (`formatVersion`, `packs` with `unitId`, `version`, `path`, `checksum`, `itemCount`, `publishedAt`, and `retiredItemIds`). The checksum is the lowercase hex SHA-256 of the pack file. `pnpm bundle-packs` in `pipeline/` builds them from `content/` into `ios/LearnApp/Resources/ContentPacks` and bumps a unit's version only when its pack changes; a test fails if they are out of date. The app now bundles only the packs, not the raw `content/` folders. Bundled packs are plain JSON (no gzip); M8 downloads can be gunzipped before caching. `ContentStore` lives in LearnKit (`Models`), not `LearnApp/Services`, so it is testable without the app. Bundled packs do not yet require `verification.passed` on each item, because the hand-authored items are not stamped; production publishing (M8) must. Confirm or change.
22. **Hearts and XP (M3, issue #16).** Picked the simplest option where docs are silent: hearts live only on the device (`HeartsStore`, saved in the shared App Group defaults; no `hearts` table in `12-data-models.md`). The 4-hour timer starts when the first heart is lost from a full set and keeps partial progress; if the device clock moves back before the timer start, the timer restarts at the new time, so nobody waits more than 4 hours. Replay and review XP halve each part (exercises and lesson bonus) and round down; no perfect bonus. "Perfect" means no wrong answer in the lesson. A lesson with no graded steps still gets the lesson bonus. `OutOfHeartsSheet` has no "Get unlimited hearts" button until the paywall (M6), and "Practice without hearts" stays hidden until completed lessons are tracked (the runner takes a `reviewLessonId`). Swiping the sheet away leaves the plain "Out of hearts" state with End lesson. The paid hearts pill (infinity symbol) waits for the M6 entitlement; `HeartsStore.hasUnlimitedHearts` is the hook. Confirm or change.
23. **Teach cards (M3, issue #63).** Picked the simplest option where docs are silent: teach cards are stored like exercises (`type: "teachCard"`, prefix `tc`, in `content/exercises/` and the pack's `exercises` array) and use the common envelope without `explanation` and `difficulty`; `language` is optional (plain text when missing). The pipeline checks them with its own `TeachCardSchema` (exported to `schemas/teach-card.schema.json`) when bundling packs, and checks that a lesson's `teachCard` refs point at a teach card in the same unit. The payload adds an optional zero-based `highlightLine` for the highlighted line in S14 (not yet in `12-data-models.md`). Payloads with an empty title or body, more than 6 code lines, or a `highlightLine` outside the code are skipped like other bad items. The primary button says "Got it" (S14), not "Continue" (`05-exercise-types.md`). The glossary term is underlined (first match in the body) but not tappable until the glossary sheet exists. The highlighted line uses a new CodeBlock `emphasis` highlight (accent tint, arrow icon) that VoiceOver reads as "Line 2, highlighted: ...". "Review the idea" on the result banner reopens the most recent teach card before the exercise in lesson order (also for a re-queued retry) as a sheet, on right and wrong answers. `teach_card_view` analytics waits for the analytics service. No teach card is authored in `u01-l01` yet (content work). Confirm or change.
24. **Lesson complete (M3, issue #18).** Picked the simplest option where docs are silent: `LessonCompleteView` shows four stat tiles (XP, accuracy, time, and hearts left when hearts are tracked; the issue adds hearts to the three in S29). Accuracy is rounded down, so one mistake never shows 100%; a lesson with no graded answers shows 100%. The AI reaction is "perfect" with no mistakes, "good" at 70% or more, "rough" below. Time runs from the first step to the last (a review started from the out of hearts flow starts its own clock). The celebration (sparkles in `celebration` plus the XP ticking up) lasts 1.5 seconds; a tap anywhere skips it; under Reduce Motion the sparkles only fade and the XP shows its final value at once. The streak row is a hook (`LessonCompleteSummary.StreakChange`) that stays hidden until streaks exist (M5); the daily goal ring, the unit complete Sparks chip, the `.boss` and `.unitComplete` variants, saving progress, the S44/S46 follow-ups, and `lesson_complete` analytics wait for their issues. The progress header hides on this screen. Confirm or change.
25. **AI provider choices (issue #67).** Fallback provider is Gemini 2.5 Flash-Lite (cheapest stable Flash-Lite, priced like Haiku 5.5); switch with `AI_FALLBACK_MODEL`. Tier C grading drops "temperature 0" because Haiku 5.5 rejects non-default sampling parameters; the model marks each rubric item and code computes the result. A model refusal is not retried on the fallback provider (so a refusal is never worked around). Prompts are `.ts` files, not `.md`, so they bundle with the functions. `ai_calls` gained `cached_input_tokens`. Confirm or change.
26. **Palette, icon, and AI badge choices (issue #52).** Picked where docs are silent: the accent moved from indigo `#3B4FD8` / `#8C9BFF` to a bluer cobalt `#2B4BDB` / `#7F9BFF` (away from the purple of most AI apps); light `celebration` darkened from `#E09A00` to `#C76A00` so the streak flame meets 3:1 on light surfaces (dark is `#FFB020`); the app icon concept is "the open loop" (ring plus amber dot), shipped as a classic 1024pt icon set with light, dark, and tinted variants rather than an Icon Composer `.icon` file; the AI badge is an ink chip (not accent) and confident mode adds a dashed outline (`AIOutputCard`); teach cards lost their AI badge because they are teacher mode. Contrast is checked by a CI script on the asset catalog, not a Swift test. Confirm or change.

## Resolved questions
- **Visual design** (was open question 4, 2026-12-17): palette, app icon, and AI badge set in issue #52. See `11-design.md` and open question 26.
- **Pool exercises and Sparks** (2026-12-03): kept as designed. Pre-generated Spot the Bug and Code Review items cost free users 1 Spark each; paid users draw from the monthly grant. About 2 full lessons a day on the free allowance.
- **Paid value at launch** (was open question 1): resolved by planning round 2. Live AI, Sparks, boss levels, streak freezes, Daily Bug archive, and early access are all paid value at launch.
- **Exercise ids and units** (was open question 6): units are `u01` to `u11`, lessons `u01-l01`, checkpoints `u01-cp`, boss levels `u01-boss`. Exercise ids keep the type prefix and use the unit id: `po_u01_0001`. See `18-lesson-plan.md`.
