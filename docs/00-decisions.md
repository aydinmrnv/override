# Decisions and open questions

A running log. Update it whenever something is decided or a new question comes up.

## Decided

### Product
- **What:** A Duolingo-style iOS app that teaches coding with AI, focused on understanding over syntax.
- **Core differentiator:** The AI is part of the exercise (spot its bug, judge its output, review its work, direct it to build), not a chatbot on the side.
- **Learning rhythm:** Every unit combines hand coding and AI-assisted coding: learn by hand, direct the AI, check the AI, fix by hand.
- **Interaction model:** Tap-first. Typing code is limited to short exercises using a custom code keyboard.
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
- **Generous free plan:** All core lessons free. AI exercises limited by daily Sparks. Hearts system.
- **Sparks:** In-app currency for AI-powered exercises. Earned (daily, streaks, referrals) or bought (consumable IAP).
- **Apple Small Business Program:** Enrolled (15% commission).
- **Goal:** $10k in year 1 (about 400 paying users).

### Design
- "Linear meets Duolingo": clean, grown-up, playful in small doses. Dark mode first-class. Code is the hero of every lesson screen.

## Open questions

1. **Primary target user.** Complete beginners, vibe coders who build with AI but feel lost, or students? Current leaning: AI-curious beginners and vibe coders. Affects onboarding, first unit, and marketing.
2. **End goal of the curriculum.** "Ship your own app with AI," "understand what AI writes," or "get a tech job"? Current leaning: ship your own app with AI and understand it.
3. **Languages.** Current plan: JavaScript + HTML/CSS first (web, renderable in Build Challenges), Python later. Confirm.
4. **AI presentation without a mascot.** How the AI looks next to its code (badge, avatar, plain label) and how teacher mode and confident mode differ visually. App icon concept also open now that the duck is gone.
5. **Final name.** Override is the working name. Check App Store, trademark, and domain availability. The App Store name `Override: Learn to Code with AI` is 31 characters (limit 30); pick a shorter form.
6. **Lifetime users and Sparks.** Lifetime users get the same monthly Spark allowance as subscribers. Confirm.
7. **Android.** Not planned for v1.
8. **Web version.** Not planned for v1. Revisit for school licenses.
9. **Predict the Output for code that throws.** The pipeline treats "throws before printing anything" as the answer `Error` (matching the `"Error"` option in the `12-data-models.md` example). Code that prints and then throws fails verification. Confirm this convention, or add an explicit field (for example `expectsError: true`).
10. **`pnpm pipeline` vs pnpm 12.** pnpm 12 ships a built-in `pipeline` command, so the documented `pnpm pipeline verify ...` runs pnpm's command instead of ours. Current workaround: `pnpm run pipeline verify ...`. Option: rename the script (for example `pnpm content verify`) and update `07-content-pipeline.md`.
11. **Exercise ids and file layout.** Sample static exercises use one file per item named after the id (`po_t1u2_0001`, `ttl_t1u2_0001`). The verifier also accepts a file holding an array of items. Confirm the id prefix scheme per type.
12. **Color palette (M1 placeholders).** `ios/LearnKit/DesignSystem/Resources/Colors.xcassets` uses placeholder values: an indigo UI accent (`#3B4FD8` light, `#8C9BFF` dark) and a warm orange/yellow `celebration` (renamed from `mascot` when the duck was dropped). All text and syntax tokens pass 4.5:1 on their backgrounds. Needs a real palette decision. M1 also added `border` and `textOnAccent` tokens (not in `11-design.md`) because buttons and pills need them.
13. **Tab icons (M1 placeholders).** Learn uses `point.topleft.down.to.point.bottomright.curvepath.fill`, Daily uses `ladybug.fill`, Profile uses `person.crop.circle.fill`. Confirm or replace with custom symbols.
14. **Haptics default.** On by default, toggle in Profile > Settings (`@AppStorage` key `settings.hapticsEnabled`). Confirm the default.
15. **LearnKit module split.** `Brand`, `DesignSystem`, `Models`, `Grading` are separate Swift package products (the widget links only `Brand` and `DesignSystem`). Confirm, or merge into fewer modules.
