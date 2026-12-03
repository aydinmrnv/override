# Decisions and open questions

A running log. Update it whenever something is decided or a new question comes up.

## Decided

### Product
- **What:** A Duolingo-style iOS app that teaches coding with AI, focused on understanding over syntax.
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
- **Audience:** Vibe coders: people already building with AI tools who feel lost when the code breaks.
- **End goal:** Ship your own small app with AI, and understand (read, judge, fix) what the AI wrote.
- **Languages:** The app teaches concepts and working with AI, not a language. Each exercise uses the language that fits: JavaScript and HTML/CSS for web topics, Python for scripts and data. No language picker. Exercise answers are verified in the pipeline (Docker), so Python needs no on-device runtime.
- **Scope:** A lean MVP ships first. In: learning path, lessons, Predict the Output, Tap the Line, Spot the Bug, Code Review, Pick the better prompt, multiple choice, fill the blank, order the steps (all pre-generated or static, no live AI), streaks, XP, daily goal, hearts, notifications, Daily Bug, Home Screen widget, subscription and founding lifetime. Out until after launch: live AI (Prompt Duel, Build Challenge, Teach It Back), Sparks and Spark packs, the AI backend, typed fixes and the code keyboard.
- **Money at launch:** Hearts plus subscription. Free: every lesson, 5 hearts, 1 heart refills every 4 hours. Paid (monthly, annual with trial, founding lifetime): unlimited hearts. See `08-monetization.md`.
- **Curriculum:** 11 units at launch, AI-first with basics woven in, each grounded in trusted course syllabi. Unit 6 teaches Git, including branches and pull requests (added 2026-12-03). The unit list is in `04-curriculum.md`.
- **Content review:** 100% owner review, made fast by a review tool in the pipeline (approve, reject, edit, keyboard shortcuts).
- **Accounts and backend:** Guest-first. Sign in with Apple to save and sync progress through Supabase. The backend also serves content packs and verifies purchases.
- **Content delivery:** Launch units are bundled in the app (works offline from first launch). New units and fixes download as versioned packs from Supabase Storage.
- **App Store name:** `Override: Code with AI` (22 characters).
- **The AI's look:** A small "AI" badge with an "AI wrote this" label next to AI-written code. Teacher and confident modes differ by copy tone and a subtle badge change. No avatar.
- **Visual design:** Placeholder colors while building. Palette, app icon, and AI badge get one design issue, done before the polish milestone.
- **Planning:** GitHub milestones with small issues (one sitting each), labels by area, and a GitHub Project board. Launch and marketing tasks live there too, under a `launch` label.

### Technical conventions
- **Predict the Output and errors:** Code that throws before printing anything has the answer `Error`. Code that prints and then throws fails verification.
- **Pipeline command:** The pnpm script is renamed to `content` (`pnpm content verify ...`) because pnpm 12 has a built-in `pipeline` command.
- **LearnKit modules:** Keep `Brand`, `DesignSystem`, `Models`, `Grading` as separate products (the widget links only `Brand` and `DesignSystem`).
- **Haptics:** On by default, toggle in Profile > Settings.

### Design
- "Linear meets Duolingo": clean, grown-up, playful in small doses. Dark mode first-class. Code is the hero of every lesson screen.

## Open questions

1. **What paid unlocks at launch.** With live AI deferred, paid at launch is only unlimited hearts (plus everything that comes later). Is that enough to sell the founding lifetime and trial, or should something else be paid at launch (for example review mode with full XP, or early access to new units)?
2. **Lifetime users and Sparks.** Lifetime users get the same monthly Spark allowance as subscribers once Sparks exist. Confirm before live AI ships.
3. **Name availability.** Check App Store, trademark, and domain availability for "Override" and reserve the App Store name early.
4. **Visual design.** Color palette (M1 placeholders: indigo accent `#3B4FD8` light, `#8C9BFF` dark, warm orange/yellow `celebration`), app icon concept, and the AI badge. One design issue before polish. M1 also added `border` and `textOnAccent` tokens (not in `11-design.md`) because buttons and pills need them.
5. **Tab icons (M1 placeholders).** Learn uses `point.topleft.down.to.point.bottomright.curvepath.fill`, Daily uses `ladybug.fill`, Profile uses `person.crop.circle.fill`. Confirm or replace with custom symbols.
6. **Exercise ids and file layout.** Sample static exercises use one file per item named after the id (`po_t1u2_0001`, `ttl_t1u2_0001`). The verifier also accepts a file holding an array of items. Confirm the id prefix scheme per type, and update unit ids for the new 11-unit path.
7. **Android.** Not planned for v1.
8. **Web version.** Not planned for v1. Revisit for school licenses.
