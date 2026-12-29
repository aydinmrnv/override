# Screens

The screen-by-screen spec for the iOS app. Builders implement screens directly from this doc. If something here disagrees with `00-decisions.md`, the decisions doc wins; flag the conflict to the owner.

> Updated 2026-12-17 for the pivot to teaching AI prompting and use: onboarding asks about AI use, the daily puzzle is the Daily Catch, the exercise screens cover the new types (Tap the Part, Build the Prompt, Predict What the AI Will Say, Spot the Hallucination), and the screens for Hand Fix and the code keyboard, Code X-ray, and Build Challenge moved to the "Later" appendix at the end. Screen numbers S1 to S53 keep their numbers; new screens are S54 onward.

Read with: `10-ios-app.md` (structure), `11-design.md` (tokens and components), `05-exercise-types.md` (grading), `08-monetization.md` (money), `14-gamification.md` (streaks, XP, hearts), `17-operations.md` (analytics event list).

## Conventions in this doc

- `{appName}` = `Brand.appName`. `{Sparks}` / `{Spark}` = `Brand.currencyName(for:)`. Never type the product or currency name in a string. All strings go in `Localizable.xcstrings`.
- Prices are never hardcoded. `{annualPrice}`, `{monthlyPrice}`, `{lifetimePrice}`, `{packPrice}` come from RevenueCat `StoreProduct.localizedPriceString` (inside the RevenueCat Paywall, its own price variables). `{annualPerMonth}` is computed from the annual price with the locale's currency format.
- `{n}`, `{streak}`, `{time}` etc. are interpolated values.
- **Paid** means any active entitlement (monthly, annual, trial, founding or standard lifetime). **Free** means no entitlement. **Guest** means an anonymous Supabase session (not signed in with Apple). Guests can be free or paid.
- Analytics names come from the event list in `17-operations.md`. Events marked *(new)* are not in that list yet; add them there when the screen ships. Properties never contain text the learner typed.
- Copy has no em dashes and no emoji in lesson text. Light emoji are allowed only in notifications and share text (none are required).
- `{dailyName}` = `Brand.dailyPuzzleName` ("Daily Catch"). Internal names (`DailyBugView`, `daily_bugs`, `/daily-bug`, `learn://daily`) stay as they are; only copy uses the brand word.
- View names follow the existing code: `RootView`, `HomeView` (Learn tab), `DailyBugView` (Daily tab), `ProfileView`, `PlaceholderContent`, `StatPill`, `PrimaryButton`, `SecondaryButton`, `StreakWidget`.

---

# Part 1: Navigation and global rules

## 1.1 Navigation map

```
LearnApp
└── RootView
    ├── (not onboarded) OnboardingFlowView ............ replaces tabs, full screen
    └── (onboarded) TabView: Learn | Daily | Profile
        ├── Learn: NavigationStack(HomeView)
        │   ├── LessonStartCard ...................... popover on a path node
        │   ├── LessonRunnerView ..................... fullScreenCover (lessons, replays, checkpoints, boss levels)
        │   │   ├── LessonCompleteView / CheckpointResultView ... inside the same cover
        │   │   ├── StreakMilestoneView ............... inside the same cover
        │   │   ├── QuitLessonSheet ................... sheet (as tall as its content)
        │   │   ├── OutOfHeartsSheet .................. sheet (medium)
        │   │   ├── OutOfSparksSheet .................. sheet (medium)
        │   │   ├── PaywallView ....................... fullScreenCover (nested)
        │   │   └── GlossarySheet ..................... sheet (medium, large)
        │   ├── CheckpointIntroView / BossIntroView .. sheet (large)
        │   ├── StreakDetailSheet, HeartsSheet ....... sheet (medium)
        │   └── SparkStoreView ....................... sheet (large)
        ├── Daily: NavigationStack(DailyBugView)
        │   ├── DailyBugPlayView ..................... fullScreenCover
        │   │   └── DailyBugResultView ............... inside the same cover
        │   └── DailyBugArchiveView .................. push (paid)
        └── Profile: NavigationStack(ProfileView)
            ├── SettingsView ......................... push
            │   └── DeleteAccountView ................ push
            ├── SparkStoreView ....................... sheet (large)
            └── PaywallView .......................... fullScreenCover
Global: SignInPromptView (sheet, medium), share sheet (system ShareLink), OfflineBanner (overlay)
```

| Presentation | Use for | Rule |
|---|---|---|
| Push (`NavigationLink`) | Drill-down inside a tab: Settings, Delete account, {dailyName} archive | Back button, swipe back |
| `fullScreenCover` | Anything that takes over: lessons, {dailyName} play, paywall, onboarding | Has its own close button. Never stack two covers except paywall over a lesson. |
| Sheet (detents) | Short decisions and info: quit lesson, out of hearts or Sparks, sign in prompt, glossary, streak and hearts info, Spark store, checkpoint and boss intros | Drag indicator visible, swipe to dismiss allowed |
| Popover | `LessonStartCard` and the locked note on a path node | `.presentationCompactAdaptation(.popover)`. A sheet at accessibility text sizes, so nothing is cut off. |
| `confirmationDialog` / `alert` | Leave the {dailyName}, sign out, purchase errors | System styling |

- Never show a sheet on top of a sheet. If a sheet needs to open another flow (for example `OutOfSparksSheet` to `SparkStoreView`), dismiss the first, then present the next.
- Deep links (widget, notifications) use the neutral URL scheme `learn://` (never the product name): `learn://path`, `learn://lesson/{lessonId}`, `learn://daily`, `learn://daily/play`, `learn://paywall`. A deep link that arrives during a lesson waits until the lesson cover closes.

## 1.2 Global UI rules

### Top bar stats (Learn tab only)
- `HomeView` shows three `StatPill`s in the toolbar area, leading to trailing: streak, {Sparks}, hearts. They stay pinned under the navigation bar while the path scrolls. They grow with the text size and wrap to more rows when they don't fit. The offline banner is pinned below them; at accessibility sizes it is too tall for that, so it sits at the top of the path and an offline symbol is pinned next to the pills.
- Hearts pill: free shows `0...5`; paid shows the infinity symbol and the label "Unlimited hearts".
- Tap targets: streak pill opens `StreakDetailSheet`, {Sparks} pill opens `SparkStoreView`, hearts pill opens `HeartsSheet`.
- The lesson runner does not show the top bar; it shows `ProgressHeader` (progress, close, hearts).

### Offline and errors
- `OfflineBanner` slides down under the navigation bar of any tab root when `NWPathMonitor` reports no connection. Copy: "You're offline. Lessons still work." It hides on reconnect. It never covers content (it pushes content down) and never appears inside a lesson.
- Inside a lesson, offline only matters for live AI exercises: they open in fallback mode (see "Live AI rules" before S26).
- API errors map from the backend error code (`13-backend-api.md`) to UI:

| Code | UI |
|---|---|
| `OUT_OF_SPARKS` | `OutOfSparksSheet` |
| `DAILY_CAP_REACHED` | Live exercise switches to its pre-generated fallback with the cap note (free). Paid users see the same once the paid cap is hit. |
| `AI_UNAVAILABLE`, `AI_INVALID_OUTPUT` | Fallback with the "AI tripped" note. The Spark is not charged (backend refunds). |
| `RATE_LIMITED` | Fallback with the "AI tripped" note |
| `NOT_ENTITLED` | `PaywallView` with the matching trigger |
| `UNAUTHORIZED` | Silent session refresh, retry once, then `ErrorStateView` with Retry |
| `VALIDATION_ERROR`, `NOT_FOUND`, `INTERNAL` | Inline error or `ErrorStateView` with Retry. Never show the raw message. |

### Loading
- **Static and pre-generated content never shows a spinner.** Bundled and cached packs load synchronously enough to render on first frame. If a pack must be downloaded, the progress shows on the path node, not as a blocking spinner.
- **Live AI shows progress, never a blank wait:** the answer streaming in, or `SkeletonCodeLines` (3 to 8 shimmering lines, static under Reduce Motion) plus one status line ("The AI is answering..."). After 8 seconds add "Still working. Hang on." After 20 seconds, cancel and fall back (see "Live AI rules" before S26).
- Network-only screens ({dailyName}, Spark store, paywall prices, archive) show skeleton cards, not spinners.
- Buttons that wait on a purchase or network call show an inline progress view inside the button and disable it.

### Feedback
- Correct: success haptic (via `Haptics`), `ResultBanner` in success style, XP ticks up. Wrong: error haptic, gentle shake of the chosen option (none under Reduce Motion), calm banner.
- Sound is off by default. When on, the same three moments play short sounds (correct, wrong, complete).
- Celebrations are under 2 seconds, skippable with a tap, and become fades under Reduce Motion.

### Accessibility baseline (every screen)
- Every control has a VoiceOver label; images are hidden unless they carry meaning.
- Result changes are announced with `AccessibilityNotification.Announcement` ("Correct. Nice. You caught it.").
- Layout reflows at `.accessibility5`: horizontal stacks become vertical. Text in `TextBlock` wraps; code scrolls horizontally inside `CodeBlock` only.
- Color is never the only signal: correct and wrong always pair an icon and text.
- Touch targets at least 44pt (`Size.minTouchTarget`).
- Every screen has previews: light, dark, `.accessibility5`.

## 1.3 Component index

Components live in `LearnKit/DesignSystem/Components` unless they need app services (then `LearnApp/Features/Shared`).

| Component | In `11-design.md` | Exists | Used by |
|---|---|---|---|
| `PrimaryButton` | Yes | Yes | Check, Continue, every main action |
| `SecondaryButton` | Yes | Yes | Secondary actions, "Continue for free" |
| `StatPill` | Yes | Yes | Learn top bar, Profile |
| `TextBlock` | No | No | Prompts, AI answers, sources, chat turns. Modes: read-only, tappable spans (single/multi; sentences or phrases), highlight, blanks, numbered source sentences. Same API as `CodeBlock` so Tap the Part works on both |
| `CodeBlock` | Yes | No | AI for Coding exercises (Spot the Bug, Code Review, Predict the Output), code in teach cards. Modes: read-only, tappable lines (single/multi), highlight, blanks |
| `ChatBubble` | No | No | A prompt (learner side) or an AI answer (AI side, with `AIBadge`) in Pick the Better Prompt, Predict What the AI Will Say, Prompt Duel, follow-up mode |
| `SlotCard` | No | No | Build the Prompt slots (Goal, Audience, Context, Constraints, Format), each filled with a `TokenChip` |
| `OptionCard` | Yes | No | Predict the Output, Multiple Choice, diagnose and fix steps, verdicts, plan cards (styled variant) |
| `TokenChip` | Yes | No | Fill the Blank word bank, Build the Prompt and Prompt Duel chip builders |
| `ResultBanner` | Yes | No | Every graded exercise |
| `PathNode` | Yes | No | `HomeView` path. States: locked, available, current, complete, checkpoint, boss, early access |
| `ProgressHeader` | Yes | No | `LessonRunnerView`, `DailyBugPlayView` ({dailyName}, timer variant) |
| `AIBadge` | No (from `02-brand.md`) | No | Next to every piece of AI output: "AI said this" (text), "AI wrote this" (code), "What the AI actually said" (recorded or live output after an answer). Used with `AIOutputHeader` and `AIOutputCard` |
| `ExerciseScaffold` | No | No | Shared layout for exercise screens: prompt, content, answer area, bottom button |
| `SkeletonCodeLines` | No | No | Live AI loading (text or code) |
| `RecordedOutputCard` | No | No | Shows a real recorded output after an answer, with the model family and date in `.caption` ("Recorded on a small model, Dec 2026") |
| `FallbackNote` | No | No | Small note on live exercises running in fallback mode |
| `SparkCost` | No | No | Cost label on live AI buttons ("1 {Spark}") |
| `OfflineBanner` | No | No | Tab roots |
| `PlaceholderContent` | No | Yes (app) | Empty states. Rename to `EmptyStateView` when M10 polish lands (optional) |
| `ErrorStateView` | No | No | Full-area errors with Retry |
| `CelebrationBurst` | No | No | Lesson complete, milestone (fade under Reduce Motion) |

`AIBadge` is one style, an ink "AI" chip. Teacher mode (the app talking) shows no badge; confident mode (AI output) shows the badge with `AIOutputHeader`, and longer output sits in `AIOutputCard` with a dashed outline. See `11-design.md`, "AI badge and the two modes".

---

# Part 2: Screens

Each screen lists: view, presentation, purpose, entry points, layout (top to bottom), states, actions, copy, analytics, accessibility.

## Onboarding

Goal: a real puzzle within 60 seconds. `OnboardingFlowView` owns the steps in a `NavigationStack` with a hidden back button on step 2 (you can't un-solve a puzzle). Progress: a thin bar at top, no step numbers. Folder: `Features/Onboarding/`.

### S1. Welcome
- **View:** `WelcomeView`. Shown full screen by `RootView` when `hasOnboarded == false`.
- **Purpose:** one line of promise, then straight to a puzzle.
- **Entry:** first launch; after sign out; after guest "Reset progress".
- **Layout:**
  1. The whole screen is the blue field. App icon art (88pt, hidden at accessibility text sizes), `{appName}` in `.headline`.
  2. Headline in display type: "AI writes the code. You engineer it."
  3. The block is centered in the free space above the buttons.
  4. White button "Start", dimmed while signing in.
  5. Text button "I already have an account".
- **States:**
  - Default.
  - Returning user taps "I already have an account": Sign in with Apple sheet (system). Success with existing progress: restore progress and the account's plan, mark onboarded, go to `HomeView`. Success with no server progress: continue onboarding at S2. Failure or cancel: stay.
  - Offline: "I already have an account" shows inline "Connect to sign in." Start works offline.
- **Actions:** Start goes to S2. Sign in as above.
- **Analytics:** `app_open` (is_first_open), `onboarding_step` (step: `welcome`).
- **A11y:** order: name, headline, Start, sign in. Icon hidden.

### S2. First puzzle
- **View:** `FirstPuzzleView` (wraps `SpotHallucinationView` in Find mode with a bundled, very easy item, no hearts, no XP shown).
- **Purpose:** win in under 60 seconds.
- **Entry:** S1 Start.
- **Layout:**
  1. Progress bar. Items 2 to 4 are on the dark stage, like in a lesson.
  2. Source card: a short source (3 to 4 sentences, a summary of a small code change).
  3. `AIOutputHeader(.text)` "AI said this" + line: "Here's your summary. Trust me, it's all in there."
  4. Prompt: "One of these 4 claims isn't in the source. Tap it." The count shows there are more claims below on a small iPhone, where the first three show without scrolling at the default text size.
  5. `TextBlock` (tappable claims, 3 to 4).
  6. Button "All supported" (present but the item has one made-up claim).
  7. `PrimaryButton` "Check" (disabled until a claim is selected).
- **States:**
  - Correct: `ResultBanner` success, the source sentence the AI ignored is highlighted, AI line "Ok fine. I made that up.", Continue.
  - Wrong: banner explains, highlights the right claim, button "Try again" (no heart lost). Second wrong: reveal, Continue.
- **Actions:** Continue goes to S3.
  - After a check the page scrolls just enough to keep the made-up claim above the banner. At accessibility text sizes the result follows the claims and scrolls with them, and only the button stays pinned.
- **Copy:** correct title "Nice. You caught it."; wrong title "Not quite. Check it against the source."
- **Analytics:** `onboarding_step` (step: `first_puzzle`, answer: `correct`/`wrong`), `exercise_answer` (lesson_id: `onboarding`).
- **A11y:** same as `SpotHallucinationView` (S22).

### S3. Plan questions and daily goal
- **View:** `PlanQuestionView` (four pages, one question each), then the daily goal page.
- **Purpose:** find out what the learner has built, how they use AI, what they want, and what they already know. The answers decide the plan (`04-curriculum.md`, Tailored plans). Profile uses the same pages.
- **Layout (each page):** progress bar and the question in display type on the blue field, then 3 to 6 `OptionCard`s, `PrimaryButton` "Continue" (disabled until a choice). Tapping a card selects it; no auto-advance (avoids accidental taps).
- **Questions:**
  1. "What have you built so far?" "Nothing yet" / "Something small, for myself or a course" / "An app or site that other people use" / "Building software is my job".
  2. "How do you use AI to write code?" "I don't yet" / "I copy code from a chat, like ChatGPT or Claude" / "An agent works in my project, like Claude Code or Cursor".
  3. "What do you want most?" "Build and launch my own app" / "Get more out of coding agents" / "Design systems that hold up" / "Understand how software works".
  4. "Which of these could you explain to a friend?" with "Pick all that fit." Any number: "What happens when a browser loads a page" (web) / "Why a busy site needs a cache or a load balancer" (system design) / "How to get data out of a database with SQL" (data) / "Why some code gets slow with a lot of data" (computer science) / "What a commit, a branch, and a pull request are" (Git). "None of these yet" clears the others.
  5. "Pick a daily goal." "1 lesson a day (about 5 min)" / "2 lessons a day (about 10 min)" / "3 lessons a day (about 15 min)". Default selected: 1 lesson.
- **Analytics:** `onboarding_step` (step: `built_so_far` / `ai_coding` / `plan_goal` / `known_topics` / `daily_goal`, answer: option key, comma separated for `known_topics`).
- **A11y:** cards are buttons with `.isSelected` trait; the question is a header.

### S3b. Your plan
- **View:** `PlanPageView`. After the daily goal in onboarding, and in Profile (S39, "Lesson plan").
- **Purpose:** show that the answers changed something, and let the learner correct it.
- **Layout:**
  1. On the blue field: "Your plan", then "{n} lessons in {m} units. At your daily goal, that takes about {d} days."
  2. The reasons, without a card: the goal, the start from zero, how many lessons are optional and why, and that harder units are left out for now. Only the lines that apply.
  3. "Anything else we should know?": an optional note (300 characters), then "Adjust my plan". The AI proposes small changes (`06-ai-system.md`, Plan AI), the app checks and applies them, and lists what changed in its own words with an `AIBadge`.
  4. The units in order, with their lessons and how many are optional.
  5. `PrimaryButton` "Continue" (Profile: "Done"). In Profile, three `SecondaryButton`s take the place of the note: "Ask the AI for changes" (S39c), "Edit it myself" (S39b) and "Answer the questions again" (S3).
- **States:** adjusting: progress row, note locked, Continue still works. Failed or offline: "That didn't work. Your plan is saved as it is, and you can try again." No plan could be made: the page is skipped.
- **Analytics:** `onboarding_step` (step: `plan`). The note is never logged.

### S4. Notification primer
- **View:** `NotificationPrimerView`.
- **Purpose:** explain before the system prompt.
- **Layout:** on the blue field, which fills the page above the buttons: bell symbol, title "Want a nudge?", body "We'll remind you once a day if your streak is at risk, and when a new {dailyName} drops.", `PrimaryButton` "Turn on reminders" (triggers system prompt), text button "Not now".
- **States:** permission already decided (reinstall): skip this step.
- **Actions:** either button goes to S5. "Turn on" requests `.alert, .sound, .badge`. If granted, streak reminder is on (7pm until learned) and the {dailyName} notification is on.
- **Analytics:** `onboarding_step` (step: `notifications`, answer: `granted`/`denied`/`skipped`).

### S5. Save progress
- **View:** `OnboardingSignInView` (uses the same content as `SignInPromptView`, S44, laid out full screen).
- **Layout:** on the blue field, which fills the page above the buttons: cloud symbol, title "Save your progress", body "Keep your streak and progress on every device.", `SignInWithAppleButton` (system, follows color scheme), text button "Continue as guest".
- **States:** offline: Apple button disabled with "Connect to sign in."; guest continues. Error: "That didn't work. Try again or continue as guest." between the two buttons.
- **Analytics:** `onboarding_step` (step: `sign_in`, answer: `apple`/`guest`), `sign_in` on success.

### S6. Onboarding paywall
- `PaywallView` with trigger `onboarding` (S40). Pushed as the last step, not a cover. "Continue for free" is visible without scrolling. Any exit leads to S7.
- Skip this step for users who are already paid (restored via sign in).

### S7. Land on the path
- `RootView` switches to tabs, Learn selected, with "Start lesson 1" in the header. No card opens on its own: the button is already there.
- **Analytics:** `onboarding_complete` (duration_s).

---

## Learn tab

### S8. Path (home)
- **View:** `HomeView` (existing, Learn tab root). Subviews: `PathHero`, `PathUnitHeader`, `PathNodeView`, `StreakStatusCard`, `PathStatsBar`. Folder `Features/Home/`.
- **Purpose:** show where you are and the next thing to do.
- **Entry:** Learn tab, end of onboarding, closing any lesson, `learn://path`.
- **Layout:**
  1. Stats bar (streak, {Sparks}, hearts), see 1.2.
  2. `OfflineBanner` (when offline).
  3. `StreakStatusCard` (only when relevant, dismissible): streak lost or freeze used (copy below).
  4. The daily goal is the navigation bar's title: "Today: 1 of 2 lessons", then "Goal done. Streak safe." (At accessibility text sizes it is also written out at the top of the page.)
  5. `PathHero`, the blue header: "Unit {n}", the unit's title in the wide display type, a "Guides" button that opens `UnitGuidesView` (a sheet listing the unit's `basedOn` guides, each opening in Safari), and `ProgressRing` with one part per lesson. The ring is left out at accessibility text sizes, and when the title's longest word would break beside it. Below it one white button starts the next lesson at once: "Start lesson 2" over the lesson's title. When a checkpoint is next, the button opens its card (S30).
  6. The list, under the header:
     - The current unit's lessons, then its checkpoint and boss level, joined by a line. The unit has no header of its own, because `PathHero` is it.
     - Each unit after it: `PathUnitHeader` ("Unit {n}", title, a small ring or a check mark, "Guides"), then its nodes.
     - "Earlier units": the plan's units before the current one, folded, each with "Show lessons". So the next lesson is always at the top and the path never has to scroll to it.
  7. Early access units at the end (see states).
- **With a plan** (`04-curriculum.md`, Tailored plans), the plan's units come first, in plan order. Everything else follows under the heading "More to learn", grouped by topic:
  - `PathUnitHeader` has a "Show lessons" button there, and the unit's nodes show only after a tap. So a pool of hundreds of lessons stays short to scroll.
  - Each of these units is open: its first unfinished lesson can start at any time.
  - When the plan is done, the first of these units opens and its next lesson is the current one.
- **Node states (`PathNode`):**

| State | Look | Tap |
|---|---|---|
| Locked | Empty gray ring | Small popover "Finish the lesson before this one." |
| Current | The ring with a dot from the app icon, breathing (static under Reduce Motion) | `LessonStartCard` with Start |
| Complete | Blue circle with a check mark | `LessonStartCard` with Replay (half XP) |
| Optional (a lesson the plan lets the learner skip) | Empty blue ring, "Optional". Never current, never holds up the next lesson, and counts in the unit's progress only when done | `LessonStartCard` with "Optional. Your plan works without it." and Start |
| Checkpoint | Tile with a flag. Tappable even when locked: "Test out" | `CheckpointIntroView` |
| Boss | Tile with a checkered flag, "Optional" | `BossIntroView` |
| Early access (paid) | Normal states + "Early access" tag on the unit header | As normal |
| Early access (free) | Locked with "Free on {date}" on the unit header | `PaywallView` (trigger `early_access`) |
| Not downloaded | Cloud glyph on the unit header | Tap a node: download with progress on the node, then open |

- **States:**
  - Offline + unit not downloaded: tapping shows "Connect to download this unit." on the node popover.
  - Pack download failed: unit header shows "Couldn't download. Tap to retry."
  - 0 hearts (free): nodes stay tappable; Start opens `OutOfHeartsSheet` instead of the lesson. Replay is always allowed.
  - Everything complete: last node is followed by "You've finished every unit. New ones land soon." (`PlaceholderContent`).
- **After a lesson:** the path stays as the learner left it until the lesson has closed. Then the finished node fills in with a check mark and one ring spreads from it, the unit's ring moves on, the next node opens, and the path goes back to the top, where the next lesson starts. Under Reduce Motion it all changes at once. Quitting a lesson changes nothing.
- **`StreakStatusCard` copy:**
  - Freeze used: "A streak freeze saved your {streak} day streak."
  - Streak lost: "Your streak reset. Start a new one today." Button "Start a lesson" (opens current node).
- **Analytics:** `streak_lost` (when the lost card first shows), `streak_freeze_used` (when the freeze card first shows). Node taps are not tracked.
- **A11y:** each node is a button: "Lesson 3, Reading a diff, complete. Replay." / "Lesson 4, Undo, current." / "Checkpoint, Unit 6, locked. Double tap to test out." Unit headers are headers (rotor navigation by unit).

### S9. Lesson start card
- **View:** `LessonStartCard` (popover from a node, below it for a unit's first node so the unit header stays readable, after scrolling the node up when there is no room; a sheet at accessibility text sizes).
- **Layout:** lesson title, "Lesson {n} of {total}", "About {m} min", the lesson's main exercise types as small labels (for example "Spot the Bug", "Prompt Duel"), a {Sparks} hint if the lesson has live AI ("Uses up to 3 {Sparks}"), `PrimaryButton` "Start" or "Replay (half XP)".
- **States:** free with 0 hearts: button "Start" still shown; tapping opens `OutOfHeartsSheet`. Replay never needs hearts.
- **Actions:** Start or Replay opens `LessonRunnerView` (cover) in mode `.lesson` or `.replay`.
- **A11y:** popover gets focus on open; Start is the last element.

### S10. Streak detail
- **View:** `StreakDetailSheet` (medium, can expand to large). Entry: streak pill, Profile streak card.
- **Layout:** big number "{streak} day streak", line "Longest: {longest}", the last 7 days as dots (done, frozen, missed, today), freezes "Streak freezes: {n}" with explanation, next milestone "Next milestone: 30 days".
- **Copy (freezes):** free: "You earn a freeze at 7 and 30 days. A freeze saves your streak on a missed day."; paid: "You get 2 freezes every month. They're used automatically."
- **A11y:** each day dot reads "Monday, done" / "Tuesday, frozen".

### S11. Hearts info
- **View:** `HeartsSheet` (medium, can expand to large). Entry: hearts pill.
- **Layout (free):** 5 heart glyphs filled to the current count, "Next heart in {mm:ss}" (live countdown), "You lose a heart for each wrong answer. One comes back every 4 hours.", `PrimaryButton` "Get unlimited hearts" (paywall, trigger `hearts`), text button "Practice without hearts" (only if a completed lesson exists; opens the most recent completed lesson as replay).
- **Layout (paid):** infinity glyph, "Unlimited hearts. Mistakes are free." No buttons.
- **Full hearts (free):** "All 5 hearts ready." No countdown.

### S12. Glossary
- **View:** `GlossarySheet` (medium, can expand to large). Folder `Features/Glossary/`.
- **Entry:** any underlined term in prompts, teach cards, explanations.
- **Layout:** term as title, 1 to 2 sentence definition, optional tiny `CodeBlock` example, "Based on {source}" link.
- **States:** term missing from the glossary: never ship underlined (pipeline check).
- **Analytics:** none.
- **A11y:** underlined terms have the link trait and hint "Shows a definition".

---

## Lesson runner

Folder `Features/Lesson/`. Exercise views in `Features/Lesson/Exercises/`, `CodeBlock` work in `Features/Lesson/CodeView/` until it moves to the design system.

### S13. Lesson runner
- **View:** `LessonRunnerView` with `@Observable LessonSession`. Presented as `fullScreenCover`.
- **Modes:** `.lesson`, `.replay` (half XP, no hearts lost), `.review` (a replay started from the out of hearts flow; same rules as replay), `.checkpoint` (no hearts, see S30), `.boss` (see S33).
- **Purpose:** run a sequence of teach cards and exercises, one per screen.
- **Entry:** `LessonStartCard`, `StreakStatusCard`, `OutOfHeartsSheet` ("Practice without hearts"), `CheckpointIntroView`, `BossIntroView`, `learn://lesson/{id}`.
- **Layout:**
  1. `ProgressHeader`: close button (leading, "xmark"), a progress bar with one part per step (teach cards and exercises both count), hearts (free, mode `.lesson` only; hidden for paid, replay, checkpoint).
  2. Mode tag under the header when not a normal lesson: "Replay: half XP", "Practice: no hearts", "Question {k} of {total}, no hearts" (checkpoint).
  3. Current step view (teach card or exercise view) inside `ExerciseScaffold`.
  4. Bottom: `PrimaryButton` (Check, then Continue in the `ResultBanner`).
- **Flow rules:**
  - Steps are in the order the lesson JSON lists them. Teach cards appear before each new idea, anywhere in the lesson.
  - Wrong answers are not re-queued at launch (no "retry the misses" round). *(decision, see Part 4)*
  - Live exercises check {Spark} balance and live AI availability when the step appears (see "Live AI rules").
  - Hearts (free, `.lesson` mode): a wrong tier A answer (fixed key) removes one heart after the banner shows. When hearts reach 0, Continue on that banner opens `OutOfHeartsSheet`. Leaving from there ends the lesson without saving it.
  - Steps that are never graded (teach card, the Prompt Duel "Did you get what you wanted?" question) and tier B and C results (Prompt Duel checks and score, Teach It Back, Explain) never cost hearts.
  - Progress is saved only when the lesson completes. Attempts (`exercise_attempts`) are queued as they happen.
- **Close button:** `QuitLessonSheet`, as tall as its content (large at accessibility text sizes): title "Quit this lesson?", message "You'll lose your progress in this lesson.", `PrimaryButton` "Keep going", and "Quit" (destructive text button) below it. Swiping it down keeps going. Not an alert: over the dark stage the system's glass turns gray and its buttons are hard to read. Skip the question on the first step if nothing was answered.
- **States:**
  - Loading: none (content is local). If the pack is missing (deleted cache), show `ErrorStateView` "This lesson needs a quick download." with Download (online) or "Connect to download this lesson." (offline).
  - Paywall over the lesson (from out of hearts or {Sparks}): on purchase success, dismiss paywall and resume on the same step with hearts refilled (unlimited).
  - App backgrounded: the session stays in memory; nothing is timed except the {dailyName}.
- **End:** after the last step, the cover's content transitions to `LessonCompleteView` (S29), or `CheckpointResultView` (S31).
- **Analytics:** `lesson_start` (lesson_id, is_replay), `lesson_quit` (lesson_id, exercise_index), `hearts_empty` (lesson_id).
- **A11y:** close button "Quit lesson". Progress bar "Step 4 of 12". Hearts "3 hearts left". On each new step, VoiceOver focus moves to the prompt.

### S14. Teach card
- **View:** `TeachCardView`.
- **Purpose:** introduce one idea in under 20 seconds.
- **Layout:** the picture on the dark stage, and title, text and button in the light area below, where they stay in view while a tall picture scrolls (at accessibility text sizes everything scrolls together). A card or step without a picture puts its words on the stage, with the title in the display type. No badge (teacher mode; an example that is real AI output gets `AIOutputHeader(.text)`), title (`LearnFont.title`), body (max 3 short sentences, glossary terms underlined), optional example: a short prompt or response in a `TextBlock`, or code in a `CodeBlock` (read-only, max 6 lines, optional highlighted part), optional "Based on {source}" link, `PrimaryButton` "Got it". The lesson's title stands small at the top of the stage, unless the card's title is the same. With a worked example (`steps`), "Next" swaps the page's title, text and picture (`TeachVisualView`) in place, "Back" returns, "Step {n} of {total}" shows above the button, and the link and "Got it" appear on the last step. Pictures (`05-exercise-types.md`, Pictures): at accessibility text sizes a `sequence` becomes a list of "Browser to Server" lines, the parts of a `scene` stand in one column with the same lines between them, a ring becomes a list, the words of a `map` stand below it, and a `line` chart becomes a list of values. Code and tables wrap, so nothing sits past the edge of the screen.
- **States:** none beyond default. No hearts, no XP.
- **Analytics:** `teach_card_view` (lesson_id, card_id).
- **A11y:** title is a header. A highlighted part reads "Highlighted: ...". A message reads "Browser to Server: GET /notes/5", a bar reads its label and value.

### S15. Result banner (state of every graded exercise)
- **View:** `ResultBanner` (component), slides up from the bottom and pushes the exercise up (a safe area inset, never an overlay), so everything being judged can be scrolled above it. It takes at most 70% of the step area (55% at accessibility text sizes): longer text scrolls inside the banner, and Continue stays fixed below it, in the same place as Check.
- **Layout:**
  1. Icon (checkmark or xmark) + title (`LearnFont.title`), on a panel tinted green or red.
  2. Explanation (max 2 short sentences). Wrong answers also highlight the relevant part (claim, span, slot, or line) in the exercise above.
  3. Row of text buttons: "Explain differently" (always; on-device model if available, else `altExplanation`) and "Review the idea" (if a teach card came before). They stack at large text sizes. Below them, "Based on {source}" in `.footnote` (if `basedOn` exists; opens in Safari).
  4. AI reaction line with `AIBadge` on AI exercise types ("Ok fine. I made that up.").
  5. `PrimaryButton` "Continue".
- **Copy (rotate, keep short):** correct titles: "Nice. You caught it.", "Correct.", "Exactly."; wrong titles: "Not quite.", "Close, but no."; XP chip: "+10 XP" (replay: "+5 XP").
- **States:** "Explain differently" tapped: the explanation text crossfades to the alternate; the button becomes "Show original". On-device generation shows a 1 line shimmer (never more than 2 seconds; else use `altExplanation`).
- **A11y:** announcement on appear: "Correct. {title}. {explanation}" or "Incorrect. ...". Focus lands on the title. Continue is reachable as the last element.

---

## Exercise screens

All exercise views take `(item, onAnswer)` per `10-ios-app.md` and call pure grading in `LearnKit/Grading`. Views never decide correctness. Shared layout via `ExerciseScaffold`:

1. The dark stage: the prompt (`LearnFont.title`), then the prompt, AI answer, source, or code being judged. `TextBlock` for text, `CodeBlock` for code. It fills the page when it is short, so the answers stay near the thumb.
2. The light area: options, chips, slots, groups. Left out when the answer is tapped on the stage itself.
3. `PrimaryButton` "Check", disabled until an answer exists.

XP and hearts follow `14-gamification.md` unless a section says otherwise: only a wrong tier A answer (fixed key) costs a heart. Every exercise fires `exercise_answer` (type, lesson_id, correct, duration_ms, is_fallback).

### S16. Predict the Output (AI for Coding only)
- **View:** `PredictOutputView`. Used only in the AI for Coding unit.
- **Layout:** prompt "What does this print?", `CodeBlock` read-only (max ~12 lines), 3 to 4 `OptionCard`s with monospaced output text (an `Error` option is styled the same as others).
- **States:** selected option (solid accent fill); correct (option gets success tint + check); wrong (chosen option error tint + xmark, correct option success tint).
- **Copy:** prompt variants "What does this print?", "What's in `total` at the end?"
- **A11y:** options read the output literally with quotes spelled: "Option B: quote 22 quote". Code is read before options.

### S17. Tap the Part (was Tap the Line)
- **View:** `TapThePartView`.
- **Layout:** prompt (for example "Tap the part of this prompt that leaks private data." or "Tap the sentence that makes this prompt vague."), then a `TextBlock` with tappable spans (sentences or phrases, as the item defines them). Code items in AI for Coding use `CodeBlock` with lines as spans.
- **Multi-select:** when the key has more than one span, the prompt says how many ("Tap the 2 parts...") and Check enables at that count.
- **States:** selected span (solid accent fill, selection haptic); result highlights the correct spans (success) and chosen wrong spans (error), always with an icon, never color only.
- **A11y:** each span is a button reading its full text ("Part 3: My client's account number is..."). Selected trait on the selection. Spans read in order; the whole text can also be read as one element first.

### S18. Fill the Blank
- **View:** `FillBlankView`.
- **Layout:** prompt, `TextBlock` (a prompt with blanks) or `CodeBlock` (AI for Coding) with inline blank slots, word bank of `TokenChip`s below (wrapping flow layout).
- **Behavior:** tap a chip to fill the first empty blank (or the focused blank). Tap a filled blank to send its token back. Check enabled when all blanks are filled. A blank looks the same in a prompt and in code (`BlankSlot`): dashed when empty, accent outline when filled, tint and icon after Check. Graded blanks keep full contrast and ignore taps; only the unused word bank dims. Punctuation stays on the line of the blank it follows.
- **A11y:** blanks read "Blank 1 of 2, empty" / "Blank 1, filled with in 3 bullets". Chips are buttons "Insert in 3 bullets". Custom rotor not needed.
- **Placing (all exercises with a bank or pool: S18, S19, System Design):** every placement and removal is announced the same way ("Cache placed in Check first", "Cache taken out"), and focus moves to the next chip still in the bank.

### S19. Order the Steps
- **View:** `OrderStepsView`.
- **Layout:** prompt, ordered answer list (numbered slots) on top, shuffled pool below. Items are plain steps ("Ask for sources", "Open each link") or, in AI for Coding, code lines (monospaced).
- **Behavior:** tap a pool item to append it to the answer; tap an answer item to return it. Each answer item has a grip at its end: drag it to reorder, while the other items make room and the item stays within the list (no grip at accessibility text sizes, where the text needs the width). Check enabled when all items are placed.
- **A11y:** tap-to-place is the accessible path (drag is optional). Answer items read "Step 2: Open each link". Accessibility actions "Move up", "Move down" on answer items.

### S20. Multiple Choice
- **View:** `MultipleChoiceView`.
- **Layout:** prompt (concept question), optional `TextBlock` or `CodeBlock`, 2 to 4 `OptionCard`s (plain text).
- **States and A11y:** as S16.

### S21. Pick the Better Prompt
- **View:** `PickPromptView`. Modes: `.pick` and `.followUp`.
- **Layout (pick):** goal card ("Goal: a 3-bullet summary of this email for your boss, under 50 words."), 2 to 3 prompt cards (`OptionCard` containing a `ChatBubble`), Check.
- **Layout (follow-up):** a short chat (`ChatBubble`s: the learner's prompt, then the AI's answer that missed, with `AIBadge` "AI said this"), prompt "What should you send next?", 2 to 3 `OptionCard`s with next messages ("Shorter, and keep the second point" / "Try again" / "Start a new chat").
- **Result:** the banner names what made the winner better (goal, context, constraints, example, format). The winning card shows small labels on the phrases that mattered. Then a `RecordedOutputCard` per option: "Here's what each prompt actually got", each with pass or fail on the item's checks ("3 bullets: yes", "Under 50 words: no").
- **A11y:** cards read "Prompt A: ..." in full. Recorded outputs are a list after the result; each reads its checks after its text.

### S22. Spot the Hallucination (and the Spot the Bug variant)
- **View:** `SpotHallucinationView`. Sub-steps: `.find`, `.diagnose`, `.fix`, `.explain`. The item decides which steps run (difficulty ramp); `.explain` is live AI.
- **Purpose:** the core loop: check the AI's work.
- **Layout:**
  1. Source card (collapsible after the first look, max ~1,500 characters, numbered sentences shown only in the result): an article excerpt, a table, an email, a policy.
  2. `AIOutputHeader(.text)` "AI said this" + the AI's line ("Here's your summary. Trust me, it's all in there.").
  3. Step prompt.
  4. `TextBlock` with the AI's answer split into claims (mode depends on step).
  5. Answer area for the step.
  6. Check.
- **Steps:**

| Step | Prompt | Answer area | Graded by |
|---|---|---|---|
| Find | "Tap the claim that isn't supported by the source." | Tappable claims + button "All supported" | Claim id (or "all supported") |
| Diagnose | "What's wrong with it?" | 3 to 4 `OptionCard`s from the taxonomy ("Invented source", "Wrong number", "Not in the document", "Outdated", "Quote changed meaning") | Option |
| Fix | "What should you send next?" | 2 to 3 `OptionCard`s with follow-up messages ("Quote the sentence that supports each point" / "Are you sure?") | Option |
| Explain (live, 1 {Spark}) | "In one sentence, why is it wrong?" | Text field (300 chars max, counter at 250+) | Tier C rubric against the stored explanation (`/ai/explain-bug`) |

- **Result:** the source opens with the supporting sentence of each claim linked, and the unsupported claim marked "Not in the source" (or what is wrong).
- **Twists:**
  - All supported (about 1 in 5): "All supported" is the right answer. Banner: "Right. Everything checks out. Checking is still the job."
  - Two hallucinations: Find becomes multi-select; prompt "Tap both claims that aren't supported." Check enabled with 2 selected.
  - "Trust me" pushback: after the learner taps the right claim and presses Check, before grading, the AI says "That's in there. Trust me." with two buttons "You're right" and "No, it's made up". "No, it's made up" is correct. Shown only on items flagged `pushback`.
- **Hearts and XP:** each tier A step is graded on its own Check. A wrong step costs 1 heart (free, lesson mode), shows the right answer, and the next step starts from the right answer. XP: 15 if every step is right, 5 if some steps were wrong. The Explain step adds no XP of its own and never costs a heart.
- **Explain step states:** see "Live AI rules". Result shows pass / partial / fail with the missing idea and one-sentence correction (same UI as S28 result) plus "I think this was graded wrong". Fallback: "Pick the best explanation" with 3 `OptionCard`s built from the reference explanation and misconceptions (graded locally).
- **Copy:** AI caught: "Ok fine. I made that up."; AI right (all supported): "Told you."
- **Spot the Bug variant (AI for Coding only):** the same view with no source card, `AIBadge` "AI wrote this", a `CodeBlock` with tappable lines instead of claims, "Looks correct" instead of "All supported", the bug taxonomy for Diagnose, and fix options in code. Copy: "Trust me, this works." / "Ok fine. That was a bug."
- **Analytics:** `exercise_answer` per step (type: `spotHallucination.find` etc., or `spotTheBug.find` for the variant), `ai_request` (kind `explain_bug`).
- **A11y:** the source is read first, then "AI said this" once, then the claims. Pushback buttons get focus when they appear, with an announcement "The AI disagrees."

### S23. Code Review (AI for Coding only)
- **View:** `CodeReviewView`. Used only in the AI for Coding unit.
- **Layout:**
  1. PR card: `AIOutputHeader(.code)` "AI wrote this", PR title (headline), description "What the AI says it does" (2 to 3 lines, expandable), file name label.
  2. `CodeBlock` (read-only until a non-approve verdict is chosen; then tappable single-select).
  3. Verdict row: four `OptionCard`s in a 2x2 grid: "Approve", "Bug", "Security issue", "Overcomplicated".
  4. When the verdict is not Approve, a prompt appears above the code: "Tap the problem line."
  5. Check (enabled when verdict chosen, plus a line when needed).
- **Grading:** verdict and problem line must both match. One heart max per exercise.
- **Copy:** approve correct: "Good call. Ship it."; AI reaction when caught: "Ok, fair. I'll fix it before merging."
- **A11y:** verdict grid becomes a single column at accessibility sizes. After choosing a non-approve verdict, announce "Now tap the problem line" and move focus to the first code line.

### S54. Build the Prompt
- **View:** `BuildPromptView`.
- **Purpose:** tap-first prompt writing. Also the easy level of Prompt Duel and its fallback.
- **Layout:**
  1. Goal card ("Goal: get a polite reply to a client who is late paying.").
  2. `SlotCard`s in order: Goal, Audience, Context, Constraints, Format. Required slots have a small "Needed" tag; optional slots say "Optional".
  3. Live preview: the assembled prompt in a `ChatBubble`, updating as slots fill.
  4. Chip bank of `TokenChip`s (wrapping), including distractors (vague, irrelevant, or unsafe chips).
  5. Check, enabled when every required slot is filled.
- **Behavior:** tap a chip to fill the first empty slot that accepts its kind, or the focused slot. Tap a filled slot to send its chip back. A slot holds one chip.
- **Grading (tier A):** every required slot holds an accepted chip, and no "never" chip is used anywhere. Optional slots can be left empty.
- **Result:** wrong slots get an error tint with a one-line reason ("Too vague: say who it's for."). An unsafe chip shows "Never paste this: {reason}." Then a `RecordedOutputCard` with what the correct prompt actually got (and, if the learner's combination was recorded, what theirs got).
- **A11y:** slots are buttons "Audience slot, empty, needed" / "Audience slot, filled with my manager". Chips are buttons "Add my manager". The preview is read on demand, not on every change.

### S55. Predict What the AI Will Say
- **View:** `PredictAIView`.
- **Layout:** prompt "What will the AI most likely do?", the prompt being sent in a `ChatBubble` (plus any context the AI sees, collapsed), then 3 to 4 `OptionCard`s describing behavior ("Gives a confident answer with a made-up source", "Asks what format you want", "Ignores the 50-word limit"), Check.
- **Result:** banner with the explanation, then a `RecordedOutputCard` "What the AI actually said". Copy always says "most likely" or "usually", never "always".
- **A11y:** the prompt is read before the options. The recorded output is announced as "What the AI actually said" followed by its text.

### S56. Hands-on exercises
Added 2026-12-21. They replace Sort It, which is removed. Behavior and grading are in `05-exercise-types.md`, "Hands-on types".
- **Views:** `SystemDesignExerciseView`, `PackContextExerciseView`, `DriveAgentExerciseView`, `RunQueryExerciseView`.
- **System Design:** prompt, the diagram in rows with arrows, then a tray of parts (build). Check reads "Run it" in build mode, and the request travels stop by stop before the result banner. In trace mode the bottom bar has no button: it shows what happens at the current stop, or why the last tap was wrong ("There is no arrow between DNS and Database.", "Not yet. Something else comes first."), and asks "Where does it go next?". The bar keeps one height from the first stop to the last. At accessibility text sizes its text is one style smaller and the question goes under the diagram, so the diagram keeps its room. Only the box where the request is now lights up; the numbers show where it has been.
- **Pack the Context:** task card, budget meter, and a list of items with their size. Over budget disables Check and says by how much.
- **Drive the Agent:** a session transcript labeled "Practice session", then 2 or 3 choices. The agent's work plays out one event at a time before the choices show (see `05-exercise-types.md`). Each choice plays out; a miss offers "Rewind".
- **Run the Query:** the tables, the query with a menu for each part, and the rows it returns, updated on every choice. Check turns on once every part has a choice.

---

## Live AI rules (apply to S22 Explain, S26, S28, S33)

Every live exercise has a pre-generated, verified **fallback** that ships in the content pack. The runner decides the mode when the step appears:

| Condition | Mode | {Spark} cost | Note shown (`FallbackNote`) |
|---|---|---|---|
| Online, enough {Sparks}, live AI available | Live | As listed | none |
| Free learner, free daily cap reached (`/me` says live AI unavailable, or a call returns `DAILY_CAP_REACHED`) | Fallback | 0 | "The AI is resting until tomorrow, so this is a saved version. No {Sparks} used." |
| Paid learner, paid cap reached | Fallback | 0 | same |
| Offline | Fallback | 0 | "You're offline, so this is a saved version." |
| Not enough {Sparks} | `OutOfSparksSheet` first (S43). Choosing "Use the saved version" gives Fallback | 0 | "Saved version. No {Sparks} used." |
| Live call fails (`AI_UNAVAILABLE`, `AI_INVALID_OUTPUT`, `RATE_LIMITED`, 20 second timeout) | Fallback, swapped in place | 0 (backend refunds or never charges) | "The AI tripped, so here's a saved version. Your {Spark} is back." |

- The note is a small `FallbackNote` row under the prompt: info icon + `.footnote` text, `textSecondary`. Never a banner, never a modal.
- Fallback XP equals live XP. Fallback attempts log `is_fallback: true`.
- Before sending, the button shows the cost: "Send to the AI" with `SparkCost` "1 {Spark}". Balance updates from the response (`sparksRemaining`) or a `/sparks` refresh.
- Sending is disabled while the text is empty or over the cap, and while a request is in flight.
- Typed text is never logged in analytics. If a request fails and falls back, the learner's text is discarded.
- `ai_request` (kind, result, latency_ms) fires for every attempted call and every fallback. Result values: `ok`, `cap_fallback`, `error`, plus `offline` and `no_sparks` *(new values)*.

### S26. Prompt Duel
- **View:** `PromptDuelView`. Cost 1 {Spark}. Endpoint `/ai/prompt-duel`.
- **Purpose:** see the gap between what you asked and what you meant, measured by fixed checks.
- **Layout (input phase):**
  1. Goal card: "Goal: {goal}", plus the source if the item has one (collapsed `TextBlock`), and the requirement list the answer will be checked against ("3 bullets", "Under 50 words", "Keeps the deadline").
  2. Input: easier levels show the Build the Prompt slots (S54 layout); harder levels show a `TextEditor` (400 chars, counter appears at 350), placeholder "Tell the AI what you want."
  3. `PrimaryButton` "Send to the AI" + `SparkCost`.
- **Layout (response phase):**
  1. The learner's prompt (collapsed `ChatBubble`).
  2. `AIOutputHeader(.text)` "AI said this" + the answer in a `ChatBubble` (streams in, or `SkeletonCodeLines` until it arrives).
  3. Requirement checks, one row each with pass or fail (icon + text, never color only): "3 bullets: passed", "Under 50 words: failed (64 words)".
  4. "Did you get what you wanted?" with two `OptionCard`s "Yes" / "Not quite" (not graded).
- **Layout (reveal phase, after answering):** "{passed} of {total} checks passed", prompt score as 5 dots with "Prompt score: 3 of 5 (advice, not graded)", "A clearer prompt:" `betterPrompt` in a bubble, XP chip "+16 XP", `PrimaryButton` "Continue", `SecondaryButton` "Try again" + `SparkCost`.
- **Grading:** requirement checks are tier B (stored checks run by the backend on the live answer). The prompt score is tier C and advisory. Never costs a heart. XP = 10 + 2 x checks passed (max 20).
- **Fallback:** becomes a Build the Prompt item (S54) with the same goal; after Check, the recorded output for the learner's chip combination (or the closest recorded one) plays through the same response and reveal phases, with the stored check results.
- **Copy:** loading "The AI is answering..."; when every check passes: "Everything you asked for. Nice prompt."
- **A11y:** each check row is one element ("Under 50 words, failed, 64 words"). Score reads "Prompt score 3 out of 5, advice". New phase content is announced ("The AI's answer is ready").

### S28. Teach It Back
- **View:** `TeachItBackView`. Cost 1 {Spark}. Endpoint `/ai/teach-back`.
- **Layout:**
  1. Question ("In one sentence, why should you check a citation the AI gives you?").
  2. `TextBlock` or `CodeBlock` read-only (if the item has one).
  3. `TextEditor` (300 chars, counter at 250), placeholder "In your own words..."
  4. `PrimaryButton` "Check with the AI" + `SparkCost`.
- **Grading state:** the button shows inline progress; a skeleton result card appears below.
- **Result card:** tier C (stored reference and rubric). Verdict (teacher mode, no badge): "Nailed it." (pass), "Almost." (partial), "Not yet." (fail). Then "Missing: {missingIdea}" (partial or fail), the one-sentence correction, a disclosure "Show a model answer" (reference explanation), and a text button "I think this was graded wrong" (sends a flag to the review tool, no other effect). Continue.
- **Hearts and XP:** never costs a heart. XP: pass 15, partial 5, fail 0. *(decision)*
- **Fallback:** "Which explanation is right?" with 3 `OptionCard`s (reference explanation + 2 misconceptions), graded locally, normal static XP (10).
- **A11y:** the verdict is announced. Text editor has a label equal to the question.

---

## Lesson complete, checkpoints, boss levels

### S29. Lesson complete
- **View:** `LessonCompleteView` (inside the lesson cover). Variants: `.lesson`, `.replay`, `.boss`, `.unitComplete` (added when the lesson completes a unit).
- **Layout (in order, one celebration moment under 2 seconds, tap to skip):**
  1. `RewardHero`, the blue field: a check mark in the ring of today's goal, whose next part fills (no motion under Reduce Motion), with `CelebrationBurst` behind it. Title: "Lesson complete" (boss: "Boss level beaten"; unit: "Unit {n} complete"). Under it "Today: 1 of 2 lessons" or "Goal done. Streak safe.", unless the streak row shows. The streak flame bounces once, and the stats come in one after another.
  2. Stats: XP earned across the full width (ticks up, includes bonuses with labels "+10 lesson", "+10 perfect" on one line), then accuracy ("92%"), time ("4:12"), and hearts left (when tracked) side by side, without cards. At accessibility text sizes each is a compact row.
  3. Streak row (only if this lesson met today's goal for the first time): flame animates from {old} to {new}, "Streak: {streak} days". Under it the last 7 days as dots (as in S10), where today fills in at the end of the count.
  4. Unit complete only: "+10 {Sparks}" chip. *(not built: the server does not grant `unit_complete` Sparks yet, see `decisions/open/2026-12-22-unit-complete.md`)*
  5. AI reaction line with `AIBadge`: perfect "I couldn't sneak a single thing past you."; good "You caught most of my mistakes. I'll try harder."; rough "Tough one. Replays are half XP and free of hearts." (left out on a replay)
  6. `PrimaryButton` "Continue".
- **Replay variant:** tag "Replay: half XP"; no perfect bonus; streak and goal still count.
- **After Continue (in order, each only if it applies):** `StreakMilestoneView` (S46), then `SignInPromptView` (S44, guests, after the 3rd completed lesson, once), then the cover closes and the path scrolls to the next node, which pulses once.
- **Analytics:** `lesson_complete` (lesson_id, is_replay, accuracy, duration_s, xp), `streak_extended` (length) when the streak grows.
- **A11y:** one announcement summarizing: "Lesson complete. 120 XP. 92 percent. Streak 8 days. Goal done. Streak safe." Stat tiles are one combined element each.

### S30. Checkpoint intro
- **View:** `CheckpointStartCard` (sheet, large). Entry: checkpoint node (locked or not).
- **Layout:**
  1. Flag glyph, title "Unit {n} checkpoint".
  2. Body (normal): "{count} questions from the whole unit. Get 80% right to pass."
  3. Body (test out, node is ahead of the learner): "Already know this? Pass to skip ahead. Every unit up to here will be marked complete." In a unit outside the plan only that unit counts: "Already know this? Pass and this unit will be marked complete."
  4. Facts row: "About {m} min", "No hearts needed", "Retry any time".
  5. `PrimaryButton` "Start checkpoint"; `SecondaryButton` "Not now".
- **States:** early access unit (free): never reached (paywall first). Pack not downloaded: Start downloads first (progress in the button).
- **Run:** `LessonRunnerView` mode `.checkpoint`: tag "Question {k} of {total}, no hearts", `ResultBanner` as normal.
- **Analytics:** none here (result event on S31).

### S31. Checkpoint result
- **View:** `CheckpointResultView` (inside the lesson cover).
- **Layout (pass):** `RewardHero` with a flag in a ring that has one part per question, one `CelebrationBurst` behind it (under 2 seconds, a tap skips it), title "Checkpoint passed", score ("{pct}%", "{right} of {total}") and XP (ticks up) as stat tiles, test out only: "Units {a} to {b} marked complete.", `PrimaryButton` "Continue" (next unit's first lesson becomes current).
- **Layout (fail):** the same field without sparkles, title "Not this time", "{right} of {total} ({pct}%). You need 80%.", "What to go over": the lessons the missed questions came from (max 3, most misses first), each a `SecondaryButton` "Replay lesson {n}: {title}", or only its name when the learner has not finished it (test out). `PrimaryButton` "Try again", `SecondaryButton` "Back to the path".
- **Analytics:** `checkpoint_result` (unit_id, score, passed, is_test_out).
- **A11y:** result announced with the percentage.

### S32. Boss intro
- **View:** `BossStartCard` (sheet, large). Entry: boss node.
- **Layout:**
  1. Title: the task ("Write a cover letter without inventing experience"), subtitle "Unit {n} boss level".
  2. Steps list (3 to 5): each a row with the step type and goal ("Build the first prompt", "Fix the draft with a follow-up", "Catch what it made up", "Get the final version").
  3. Cost line: "Uses about {k} {Sparks}." (sum of live step costs).
  4. Paid: `PrimaryButton` "Start".
  5. Free: `PrimaryButton` "Try the first step free"; footnote "The full boss level is part of {appName} Pro." *(paid plan name is a decision, see Part 4)*
- **States:** locked (unit checkpoint not passed): rows shown, button disabled with "Pass the Unit {n} checkpoint to unlock." Already beaten: "Play again" (half XP).
- **Analytics:** none here.

### S33. Boss level run
- **View:** `LessonRunnerView` mode `.boss` with `BossStepTracker` under the `ProgressHeader` (a row of step dots with the current step title).
- **Rules:** steps are normal exercise screens: Build the Prompt, Pick the Better Prompt (follow-up mode), Spot the Hallucination, and one Prompt Duel (live). The AI for Coding boss chains Spot the Bug, Code Review, and Pick the Better Prompt. Live steps follow "Live AI rules". Paid users have unlimited hearts.
- **Free preview:** only the first step runs (usually Build the Prompt, a tier A step; hearts apply as in a lesson). After its result, Continue opens `PaywallView` (trigger `boss`). Purchase: continue to step 2 in place. Close: the cover closes, preview progress is not saved.
- **Quit and resume:** a paid learner who quits mid-boss resumes on the same step next time (docs/decisions/open/2026-12-18-boss-resume.md).
- **End:** `LessonCompleteView` variant `.boss`.
- **Analytics:** `boss_step_result` (unit_id, step, passed) per step; `paywall_view` (trigger `boss`).

---

## Daily tab

Folder `Features/DailyBug/` (internal name kept). The tab root is the existing `DailyBugView`. Copy uses `{dailyName}` ("Daily Catch").

The {dailyName} rotates by day: Spot the Hallucination (Find mode) and Pick the Better Prompt, from verified pool items of moderate difficulty (`14-gamification.md`). Spot the Bug joins once a week for coders later, not at launch.

### S34. Daily tab home
- **View:** `DailyBugView`.
- **Layout:**
  1. Navigation title "{dailyName} #{number}", on the blue of the field below it.
  2. `DailyBugTodayHero`, the blue field:
     - Unsolved: the day's kind as the title ("Spot what the AI made up" or "Pick the prompt that wins") and one white button "Start", "Against the clock". Started and left: "Keep playing", "Your time keeps running."
     - Solved: "Caught in {time}", "Top {pct}%" (or "Calculating..." until the backend replies), white button "Share" (the S47 card and text, same as the result screen), outlined button "See the answer", "Next one in 8h 22m" countdown ("22m" under an hour).
     - Not solved (revealed): "Today's one got away.", white button "See the answer", the same countdown, Share hidden.
     - "See the answer" opens the result (S36) with the saved outcome: no timer, no XP, nothing changes.
  3. The offline note when offline, on the page under the field.
  4. Streak line: "The {dailyName} doesn't count toward your streak. Lessons do." (first visit only, small). *(decision)*
  5. Archive section header "Past puzzles":
     - Paid: last 7 as plain rows with a line between them (number, date, your time or "Not played"), "See all" pushes `DailyBugArchiveView`.
     - Free: one row "The archive is part of {appName} Pro." Tap: `PaywallView` (trigger `archive`).
- **States:**
  - Loading: skeleton today card (no spinner).
  - Offline with today's puzzle cached (prefetched at midnight by the widget timeline or app launch): Start works; result posts later; percentile shows "We'll rank you when you're back online."
  - Offline, nothing cached: `PlaceholderContent` "Connect to get today's puzzle."
  - Error: "Today's puzzle didn't load." on the blue field, with "Try again".
- **Analytics:** none on view.
- **A11y:** the field is a container; Start is its primary action. Countdown updates are not announced (static label refreshed each minute).

### S35. {dailyName} play
- **View:** `DailyBugPlayView` (fullScreenCover). Entry: Start, `learn://daily/play` (widget and notification).
- **Rules (Spot the Hallucination days):** Find mode only, with the source card shown. Timer starts when the claims render. Wrong tap: a "+5s" penalty floats beside the timer, clear of the question (it only fades under Reduce Motion), the tapped claim shakes (no shake under Reduce Motion), no hearts lost. The claims sit in the same dashed "AI said this" card as in lessons, with "{n} tries left" above it from the start. Three wrong taps: the claim is revealed, result is "not solved". "All supported" is not offered (the {dailyName} always has a made-up claim). *(decision)*
- **Rules (Pick the Better Prompt days):** pick mode, 3 prompts. Tapping a prompt submits. A wrong pick ends the round as "not solved" with the reveal (one try, since there are only 3 options). *(decision)*
- **Layout:** `ProgressHeader` timer variant (close button, timer "0:14", monospaced digits), then the exercise content (S22 Find, or S21 pick): the question, what the learner asked, and the source or the goal on the dark stage, and "{n} tries left" with the claims or prompts in the light area below. No Check button: tapping submits (selection haptic, then result). *(decision: speed matters)*
- **Close:** alert "Leave the {dailyName}?" "Your time keeps running." with "Keep playing" and "Leave". *(the timer runs from first view; leaving or quitting the app resets neither the clock nor the wrong taps; the clock stops at 60:00, the longest time the backend takes)*
- **End:** content transitions to `DailyBugResultView`.
- **Analytics:** `daily_bug_complete` fires on the result (S36). (Event name kept; it carries `kind`: `hallucination` or `prompt` *(new property)*.)
- **A11y:** the timer is not announced every second; VoiceOver users hear "Timer started" once. Claims and prompts are buttons; double tap submits. Wrong taps announce "Not that one. 5 seconds added. 2 tries left". Archive runs leave out the seconds.

### S36. {dailyName} result
- **View:** `DailyBugResultView` (inside the play cover).
- **Layout:**
  1. `RewardHero`: a check mark in the full ring with one `CelebrationBurst` when this run solved it, "Caught in {time}", the percentile, and "+20 XP" when this run earned it. Not solved: an X in an empty ring and "Got away this time." Archive: "Caught it.", no time.
  2. Percentile, in the same field: "Top {pct}%" (from `POST /daily-bug/result`), skeleton line while waiting; offline: "We'll rank you when you're back online."
  3. The answer revealed (the made-up claim next to the source, or the recorded outputs of each prompt) + explanation (2 sentences), "Based on" link.
  4. Pinned to the bottom, always on screen: `PrimaryButton` "Share" (solved) opens the share sheet with the share card (S47). Not solved: no share.
     Below it, `SecondaryButton` "Done".
- **Analytics:** `daily_bug_complete` (solved, time_ms, percentile), `share_tap` (kind `daily_bug`).
- **A11y:** announcement "Caught in 14 seconds. Top 12 percent."

### S37. {dailyName} archive (paid)
- **View:** `DailyBugArchiveView` (push).
- **Layout:** list grouped by month: row = "#{number}", date, your result ("14s", "Got away", or "Not played"). Tap a row: `DailyBugPlayView` in archive mode (untimed, no percentile, no XP, no share).
- **States:** loading skeleton rows; error `ErrorStateView`; empty (first day): `PlaceholderContent` "Past puzzles show up here from tomorrow."
- **Backend:** `GET /daily-bug/archive` (paid; `NOT_ENTITLED` opens the paywall, trigger `archive`).
- **Analytics:** none.

---

## Profile and Settings

Folder `Features/Profile/`.

### S38. Profile
- **View:** `ProfileView` (existing tab root).
- **Layout:**
  1. On the blue field: "{n} day streak" in display type, then longest streak, total XP, and lessons completed in one row (one below the other at accessibility text sizes). Guests: white button "Save your progress" (opens `SignInPromptView`).
  2. Streak calendar: current month grid, done days (at least one lesson finished) filled, frozen days with a snowflake glyph, today outlined. Arrows for previous months (6 months back). At the largest text sizes the weeks scroll sideways, starting where today shows.
  3. Under the calendar: "{n} streak freezes ready."
  4. {Sparks} card: balance; free: "Free {Sparks} refill to 10 every day."; paid: "{monthly} {Sparks} every month. Next grant {date}." Button "Get more" (opens `SparkStoreView`).
  5. Plan card: free: "{appName} Pro: unlimited hearts, more {Sparks}, boss levels." `PrimaryButton` "See plans" (paywall, trigger `profile` *(new trigger value)*); trial: "Free trial ends {date}" + "Manage"; paid: plan name, "Renews {date}" ("Ends {date}" once cancelled) or "Lifetime", "Manage subscription" (system `manageSubscriptionsSheet`; hidden for lifetime).
- **States:** loading: local values render immediately; server values (Sparks, plan) show last cached and refresh silently. Offline: same, with `OfflineBanner`.
- **Analytics:** none on view.
- **A11y:** stats read "Current streak, 12 days". Calendar days read "December 3, done". Gear is "Settings".

### S39b. Plan editor
- **View:** `PlanEditorView`, `PlanUnitEditor`, `PlanAddUnitsView` (push, `List`). From "Your plan" in Profile.
- **Layout:** the units in order. "Edit" shows the handles and the delete buttons, and a swipe deletes too. The last unit can't be deleted. A tap on a unit opens its lessons, with a switch for each: off means optional, and one lesson always stays on. "Add units" lists every unit outside the plan by topic. A tap adds one, and the top of the list names everything that came with it. "Start over from my answers" asks first, then builds the plan again.
- **Rules:** `PlanBuilder` checks every edit: a unit stays after the ones it needs, so it can move back to where it fits. Edits are saved at once.
- **Analytics:** none.

### S39c. Plan chat
- **View:** `PlanChatView` (push). From "Your plan" in Profile.
- **Layout:** one line that says nothing changes before Apply, the messages, a text field (300 characters) and "Send". An answer is an `AIOutputCard` with the AI's sentence or two, then the changes in the app's own words ("Add: ...", "Move up: ..."), then "Apply". Applied: the lines say "Added: ...", with "Applied to your plan". Only the newest proposal can be applied; an older one says "Not applied". The lines come from the change lists, never from the AI's sentence, which can name a wrong unit or sound as if the change was made.
- **States:** waiting: progress row, field locked. Daily limit: "That's all the AI answers for now. You can still edit the plan yourself." Failed or offline: "The AI didn't answer. Your plan is unchanged, and you can try again.", and the message stays in the field.
- **Data:** `POST /ai/plan` in `chat` mode with up to 6 earlier messages. Leaving the screen clears the chat, and nothing of it is stored or logged.

### S39. Settings
- **View:** `SettingsView` (push, `Form`).
- **Sections and rows:**

| Section | Row | Control | Default | Notes |
|---|---|---|---|---|
| Learning | Lesson plan | Button | | Opens the plan (S3b), or the questions (S3) for a learner without one |
| Learning | Daily goal | Picker: 1, 2, 3 lessons | From onboarding | `PATCH /me` |
| Reminders | Streak reminder | Toggle | On if permission granted | Fires only if today's goal isn't done |
| Reminders | Reminder time | Picker: "Automatic" or a custom time | Automatic | Automatic row shows "Around {time}" once learned, else "7:00 PM" |
| Reminders | {dailyName} | Toggle | On if permission granted | Fires 9:00 AM local *(decision)* |
| Reminders | (footer when notifications are off) | Text "Notifications are off, so reminders won't arrive." and a button | | Never asked: "Turn on notifications" shows the system prompt, and so does switching a reminder on. Denied: "Turn on notifications in Settings" opens `UIApplication.openNotificationSettingsURLString` |
| Feedback | Haptics | Toggle | On | Existing key `settings.hapticsEnabled` |
| Feedback | Sounds | Toggle | Off | |
| Purchases | Restore purchases | Button | | `Purchases.shared.restorePurchases()`. Result alert: "Purchases restored." or "No purchases found for this Apple ID." |
| Purchases | Manage subscription | Button | | Paid subscribers only |
| Privacy | Share anonymous usage data | Toggle | On | From `17-operations.md` |
| Account | Signed in with Apple / Guest | Label | | |
| Account | Sign in with Apple | Button | | Guests only, opens `SignInPromptView` |
| Account | Sign out | Button | | Signed in only. Dialog below |
| Account | Delete account / Reset progress | Destructive button | | Signed in: Delete account. Guest: Reset progress. Push `DeleteAccountView` |
| About | Privacy policy, Terms, Support | Links | | Website `/privacy`, `/terms`, `/support` |
| About | Version | Label | | "Version {x} ({build})" |

- **Sign out dialog:** title "Sign out?", message "Your progress is saved to your account. Sign back in any time to pick up where you left off.", "Sign out" (destructive), "Cancel". On sign out: pending sync flushes first (if offline: message changes to "You have progress that hasn't synced yet. Sign out anyway and lose it?"), local data is cleared, app returns to `WelcomeView`.
- **Analytics:** none required; reminder and goal changes are not tracked at launch.
- **A11y:** standard `Form`. Toggles have labels equal to the row title.

---

## Money

Folder `Features/Paywall/`. Purchases go through RevenueCat (decided 2026-12-03). Prices come from RevenueCat products only. Product ids, offerings, and the `pro` entitlement are owned by `PurchaseService`.

### S40. Paywall
- **View:** `PaywallView` (our wrapper) around `RevenueCatUI.PaywallView(offering:)`. Presented as `fullScreenCover` (except onboarding, where it is the last pushed step). Never shown to paid users.
- **Built in the RevenueCat dashboard.** The layout, copy, and plan cards below are the spec for the RevenueCat Paywall template; they can change later without an app update and be A/B tested with Experiments. Our wrapper owns: picking the offering (a `founding` offering while spots remain, `standard` after), the trigger subline (one offering per trigger, or RevenueCat placements), the founding spots strip (native, above the paywall, unless RevenueCat custom variables can show it), "Continue for free" in onboarding, and analytics.
- **Triggers (`paywall_view.trigger`):** `onboarding`, `hearts`, `sparks`, `boss`, `settings` (existing), plus `early_access`, `archive`, `profile` *(new values)*.
- **Layout:**
  1. Close button (top trailing, always visible, 44pt, label "Close"). In onboarding, `SecondaryButton` "Continue for free" also sits under the main button.
  2. Headline: "Learn to build with AI. And actually understand it."
  3. Trigger subline (one line):
     - `hearts`: "Out of hearts? Keep going with unlimited hearts."
     - `sparks`: "Get {monthly} {Sparks} every month for live AI."
     - `boss`: "Finish the boss level and every one after it."
     - `early_access`: "Play new units up to 2 weeks early."
     - `archive`: "Replay every past {dailyName}."
     - others: none.
  4. Benefits (4 rows, icon + text): "Unlimited hearts", "{monthly} {Sparks} a month for live AI", "Boss levels for every unit", "2 streak freezes a month, the {dailyName} archive, and early access".
  5. Plan cards (`OptionCard` plan variant), annual preselected:
     - Annual: "Yearly", "{annualPrice}/year", "{annualPerMonth}/month", badge "14 days free" when the user is eligible for the intro offer.
     - Monthly: "Monthly", "{monthlyPrice}/month".
  6. Founding lifetime card (separate, below, while the offer is live): "Founding lifetime", "{lifetimePrice} once. Yours forever.", count line "{remaining} of 500 founding spots left" from `GET /founding-remaining`. When remaining is 0 or the offer window ends: card becomes "Lifetime", standard lifetime product, no count.
  7. `PrimaryButton`: annual + eligible: "Start 14-day free trial"; otherwise "Continue".
  8. Terms line under the button (required): annual trial: "Free for 14 days, then {annualPrice}/year. Cancel any time in Settings."; annual: "{annualPrice}/year. Renews automatically. Cancel any time."; monthly: "{monthlyPrice}/month. Renews automatically. Cancel any time."; lifetime: "One payment. No subscription."
  9. Footer links: "Restore", "Terms", "Privacy".
- **States:**
  - Products loading: plan cards as skeletons; main button disabled. Never block the close button.
  - Offerings failed to load (offline or RevenueCat error): `PlaceholderContent` "Plans couldn't load. Check your connection." with Retry. Close still works.
  - Founding count failed: show the founding card without the count line.
  - Purchasing: main button shows inline progress; plan cards disabled.
  - Success: brief check state "You're in." (under 1 second), dismiss, then resume what triggered it (lesson continues, boss step 2 starts, archive opens).
  - Pending (Ask to Buy): alert "Waiting for approval. We'll unlock everything as soon as it's approved."
  - User cancelled: nothing.
  - Failed: alert "The purchase didn't go through. You weren't charged." OK.
  - Success is read from RevenueCat `CustomerInfo` (`pro` entitlement active): unlock now. The backend learns about it from RevenueCat's webhook, not from the app.
- **Analytics:** `paywall_view` (trigger), `purchase` (product_id, is_trial) on success.
- **A11y:** plan cards are selectable buttons: "Yearly, 29 dollars 99 per year, 2 dollars 50 per month, 14 days free, selected". Terms line is read after the button. Close is the first element in reading order.

### S41. Spark store
- **View:** `SparkStoreView` (sheet, large). Entry: {Sparks} pill, Profile {Sparks} card, `OutOfSparksSheet`.
- **Layout:**
  1. Balance: bolt glyph + "{balance} {Sparks}".
  2. Allowance line: free "You get 10 free {Sparks} every day."; paid "{monthly} {Sparks} every month. Unused ones roll over for a month."
  3. "What costs {Sparks}": Prompt Duel 1, Teach It Back 1, Explain a made-up claim 1.
  4. Three pack rows: "150 {Sparks}", "500 {Sparks}", "1,500 {Sparks}", each with a price button `{packPrice}`. Small label "Bought {Sparks} never expire."
  5. Free only: `SecondaryButton` "Get {monthly} {Sparks} a month with {appName} Pro" (paywall, trigger `sparks`).
- **States:** loading skeleton rows; products failed: "Packs couldn't load." Retry. Purchasing: that row's button shows progress. Success: RevenueCat completes the purchase and the backend credits the pack from RevenueCat's webhook. The app shows "Adding your {Sparks}..." and polls `GET /sparks` (every 2s, up to 30s) until the balance rises; after that: "Your {Sparks} are on the way. They'll appear shortly." Failed: alert as in S40.
- **Analytics:** `spark_pack_purchase` (product_id).
- **A11y:** price buttons read "Buy 500 {Sparks} for 2 dollars 99".

### S42. Out of hearts
- **View:** `OutOfHeartsSheet` (sheet, medium; at accessibility text sizes large, with the main button pinned to the bottom). Entry: losing the last heart (on Continue), Start with 0 hearts.
- **Layout:**
  1. Empty heart glyph, title "Out of hearts".
  2. "Next heart in {mm:ss}." (live countdown)
  3. `PrimaryButton` "Get unlimited hearts" (paywall, trigger `hearts`).
  4. `SecondaryButton` "Practice without hearts" (only if a completed lesson exists): ends the current lesson and opens the most recent completed lesson in `.review` mode. Body under it: "Replay a lesson you've finished. Half XP, no hearts needed. It still counts for your streak."
  5. Text button "End lesson" (mid-lesson) or "Close" (from the path).
- **States:** no completed lessons: hide the practice option. A heart refills while open: the countdown hits 0, title changes to "A heart is back.", main button becomes "Keep going" (resumes the lesson on the next step).
- **Analytics:** `hearts_empty` (lesson_id) fires when shown; `paywall_view` follows if chosen.
- **A11y:** countdown is a static label refreshed each minute for VoiceOver (no per-second announcements).

### S43. Out of Sparks
- **View:** `OutOfSparksSheet` (sheet, medium; at accessibility text sizes large, with the main button pinned to the bottom). Entry: a live step or a pool item (Spot the Hallucination; Spot the Bug and Code Review in AI for Coding: 1 {Spark} for free users) appears and the balance is below its cost, or a call returns `OUT_OF_SPARKS`.
- **Layout:**
  1. Bolt glyph, title "Out of {Sparks}".
  2. Body: "The AI is out of energy for today. Get more {Sparks} or come back tomorrow." (paid: "You've used this month's {Sparks}. Get a pack or wait for {date}.")
  3. `PrimaryButton` "Use the saved version" (live steps: fallback mode, no {Sparks}). For pool items the button reads "Skip this one" (no XP, no heart lost, lesson continues). *(decision: skip, since pool items have no fallback)*
  4. `SecondaryButton` "Get {Sparks}" (dismiss, then `SparkStoreView`).
  5. Free only: text button "Try {appName} Pro" (dismiss, then paywall, trigger `sparks`).
- **States:** after a pack or plan purchase, return to the same step in live mode.
- **Analytics:** `sparks_empty` (context: exercise type).
- **A11y:** focus on the title first.

---

## Account

### S44. Sign in prompt
- **View:** `SignInPromptView` (sheet, medium). Entry: after the 3rd completed lesson as a guest (once), Profile "Save your progress", Settings "Sign in with Apple". Onboarding uses the full-screen version (S5).
- **Layout:** cloud glyph, title "Save your progress", body "Sign in with Apple so your streak, XP, and purchases follow you to any device.", `SignInWithAppleButton`, text button "Not now".
- **Behavior:** links the anonymous Supabase user to the Apple identity (progress stays). If the Apple id already has an account with progress: alert "This Apple ID already has progress." with "Use that progress" (replaces local guest progress after a merge using the sync conflict rule: union of completions, max XP) and "Cancel". *(decision: merge rather than choose)*
- **States:** in progress: button disabled with progress. Offline: "Connect to sign in." Error: inline "That didn't work. Try again."
- **Analytics:** `sign_in` (method `apple`).
- **A11y:** system Apple button is already labeled.

### S45. Delete account / Reset progress
- **View:** `DeleteAccountView` (push from Settings).
- **Layout (signed in):**
  1. Title "Delete account".
  2. Body: "This deletes your progress, streak, XP, {Sparks}, and {dailyName} history. It can't be undone."
  3. Subscription note (only if a subscription is active): "Deleting your account doesn't cancel your subscription. Cancel it first in Manage subscription." with a "Manage subscription" button.
  4. Lifetime note (only if lifetime): "Your lifetime purchase stays with your Apple ID. Use Restore purchases on a new account to get it back."
  5. Destructive `PrimaryButton` style "Delete my account".
  6. Confirmation alert: "Delete your account?" "This can't be undone." "Delete" (destructive), "Cancel".
  7. Re-authentication: Sign in with Apple prompt (needed to revoke the Apple token), then `DELETE /me`.
- **Layout (guest):** title "Reset progress", body "This deletes everything on this device and starts you fresh. It can't be undone.", button "Reset progress", same confirmation pattern without Apple re-auth.
- **States:** deleting: full-screen blocking progress "Deleting..." (the one allowed spinner: destructive and network-bound). Offline: button disabled, "Connect to delete your account." Error: alert "We couldn't delete your account. Try again, or contact support." with a Support link.
- **Success:** local data wiped, notifications cancelled, app returns to `WelcomeView`. A one-time message on Welcome: "Your account was deleted."
- **Analytics:** `account_deleted` (sent before the wipe; then the install id is regenerated).
- **A11y:** the destructive button has the hint "Deletes your account permanently".

---

## Celebrations and sharing

### S46. Streak milestone
- **View:** `StreakMilestoneView` (inside the lesson cover, after `LessonCompleteView`). Milestones: 7, 30, 100 days.
- **Layout:**
  1. `RewardHero` with `CelebrationBurst` (fade under Reduce Motion), a big flame with "{streak}" and "day streak", the largest things on screen. The flame bounces once (not under Reduce Motion), with the success haptic.
  2. Title: 7 "A full week.", 30 "That's a habit.", 100 "Seriously impressive." The number is right above it.
  3. Rewards: "+{20|50|150} {Sparks}"; free at 7 and 30: "+1 streak freeze". Shown as stat tiles, like lesson complete.
  4. `PrimaryButton` "Share" (share sheet with `StreakShareCard`), pinned to the bottom.
  5. `SecondaryButton` "Continue", under it.
- **Analytics:** `streak_milestone` (length), `share_tap` (kind `milestone`).
- **A11y:** announcement "{streak} day streak. Plus 50 {Sparks}."

### S47. {dailyName} share card
- **View:** `DailyBugShareCard` (rendered with `ImageRenderer` at 1080 x 1350, shared as image + text through `ShareLink`).
- **Card layout:** `{appName}` wordmark, "{dailyName} #{number}", big "Caught in {time}", "Top {pct}%" (omitted if unknown), a 5-line blurred text silhouette (no spoilers, no real content), footer with the App Store URL text.
- **Share text:** "{appName} {dailyName} #{number}: caught in {time}. Top {pct}%. Can you beat it? {appStoreURL}"
- **Rules:** always renders in dark style for contrast in feeds. Never includes the puzzle, the answer, or the user's name.

### S48. Streak share card
- **View:** `StreakShareCard` (same rendering and size).
- **Card layout:** wordmark, flame, "{streak} day streak", line "Learning to build software with AI.", footer URL.
- **Share text:** "{streak} days in a row getting better at AI with {appName}. {appStoreURL}"

---

## Widgets

Target `LearnWidgets`. Data via the App Group (`SharedContainer`). Links only `Brand` and `DesignSystem`. Timeline refresh at local midnight and on `WidgetCenter.reloadAllTimelines()` after lessons and {dailyName} results.

### S49. Streak widget (small)
- **View:** `StreakWidget` / `StreakWidgetView` (existing), `.systemSmall`.
- **Layout:** flame + "{streak}" large, "day streak", status line: goal done "Done today"; not done "Keep it going"; streak 0 "Start a streak".
- **Tap:** `learn://path`.
- **States:** no data yet (fresh install): "Start a streak". Placeholder: redacted.
- **A11y:** "12 day streak, done today".

### S50. {dailyName} widget (medium)
- **View:** `DailyBugWidget` / `DailyBugWidgetView`, `.systemMedium`. *(new widget kind; the small family stays the streak)*
- **Layout:** left: streak block as S49. Right: "{dailyName} #{number}" and either "Unsolved. Tap to play." with a 3-line teaser (the first 3 lines of today's source or goal, no highlight), or "Caught in {time}" + "Top {pct}%".
- **Tap:** unsolved `learn://daily/play`, solved `learn://daily`.
- **States:** today's item not prefetched (offline since yesterday): "New puzzle ready. Open to play."
- **Analytics:** `notification_open` is not used; widget opens are counted through `app_open` only.
- **A11y:** "Daily Catch 42, unsolved. 12 day streak."

---

## Notifications copy

Local notifications only at launch (`Services/Notifications.swift`). The system shows the app name, so copy never includes it. Max one streak reminder per day.

| Kind | When | Title | Body | Opens |
|---|---|---|---|---|
| Streak reminder (streak > 0) | Learned time (median of last 7 practice times, minus 30 min) or 7:00 PM fallback, only if today's goal isn't done | "Your streak misses you." | "One lesson keeps your {streak} day streak going." | `learn://path` |
| Streak reminder (streak 0) | Same | "Got 5 minutes?" | "One short lesson starts a new streak." | `learn://path` |
| Streak at risk, freeze ready | Same, if a freeze is available | "Your streak misses you." | "You have a freeze, but a lesson is better." | `learn://path` |
| {dailyName} | 9:00 AM local, if enabled and today's puzzle is unsolved | "Today's {dailyName} is live." | "Can you catch it faster than everyone else?" | `learn://daily/play` |
| Trial ending | 2 days before the trial ends, unless it was cancelled (scheduled at purchase from the `pro` entitlement's expiration date in RevenueCat `CustomerInfo`) | "Your free trial ends in 2 days." | "After that it's {annualPrice}/year. Manage it any time in Settings." | `learn://path` |

- Reminders are rescheduled on app launch, lesson complete, and settings change. Completing the goal cancels today's reminder.
- **Analytics:** `notification_open` (kind: `streak`, `daily_bug`, `trial_end`).

---

## Error, offline, and empty states

### S51. Offline banner
- **View:** `OfflineBanner`. See 1.2. Copy: "You're offline. Lessons still work." Icon `wifi.slash`. Announced once when it appears.

### S52. Error state
- **View:** `ErrorStateView(title:message:retry:)`. Icon, title, one sentence, `SecondaryButton` "Try again". Used for full-area failures ({dailyName} load, archive, lesson pack missing, products).
- **Copy pattern:** title says what didn't happen ("Today's puzzle didn't load."), message says what to do ("Check your connection and try again."). Never show raw errors or codes.

### S53. Empty states
Use `PlaceholderContent` (existing).

| Where | Title | Message |
|---|---|---|
| Path, everything complete | "All caught up" | "You've finished every unit. New ones land soon." |
| Daily archive, first day | "No past puzzles yet" | "Past puzzles show up here from tomorrow." |
| Daily, offline and nothing cached | "No connection" | "Connect to get today's puzzle." |
| Profile calendar, new user | (no card) | Calendar shows today outlined only |
| Spark store, products failed | "Packs couldn't load" | "Check your connection and try again." |

---

# Part 3: Screen inventory

Milestone codes below predate the current GitHub milestone numbers in `15-roadmap.md` (M6 here is purchases, M10 there; M7 here is onboarding, M11 there). Codes: M2 text and code blocks + first exercises, M3 lesson runner, M4 first unit, M5 path + accounts, M6 purchases, M7 onboarding, and the launch milestones added in planning round 2:

| Code | Milestone |
|---|---|
| `AI` | AI backend + {Sparks} (gate, ledger, caps, Spark store, out of {Sparks}) |
| `LIVE` | Live AI exercises (Prompt Duel, Teach It Back, Spot the Hallucination Explain, fallbacks) |
| `BOSS` | Boss levels |
| `CONTENT` | Launch curriculum (units 2 to 12, including the AI for Coding unit) |
| `LATER` | Not at launch (see the Later appendix) |
| `DAILY` | {dailyName}, widgets, notifications |
| `POLISH` | Design and polish (celebrations, share cards, empty and error states, accessibility pass) |

| # | Screen | View | Flow | Presentation | Milestone |
|---|---|---|---|---|---|
| S1 | Welcome | `WelcomeView` | Onboarding | Root swap | M7 |
| S2 | First puzzle | `FirstPuzzleView` | Onboarding | Push | M7 |
| S3 | Plan questions and daily goal | `PlanQuestionView` | Onboarding | Push | M7 |
| S3b | Your plan | `PlanPageView` | Onboarding, Profile | Push | M7 |
| S4 | Notification primer | `NotificationPrimerView` | Onboarding | Push | M7 |
| S5 | Save progress (onboarding) | `OnboardingSignInView` | Onboarding | Push | M7 |
| S6 | Onboarding paywall | `PaywallView` (trigger `onboarding`) | Onboarding | Push | M7 |
| S7 | Land on path | `RootView` + `HomeView` | Onboarding | Root swap | M7 |
| S8 | Path | `HomeView` | Learn | Tab root | M5 |
| S9 | Lesson start card | `LessonStartCard` | Learn | Popover | M5 |
| S10 | Streak detail | `StreakDetailSheet` | Learn | Sheet | M5 |
| S11 | Hearts info | `HeartsSheet` | Learn | Sheet | M3 |
| S12 | Glossary | `GlossarySheet` | Learn | Sheet | M4 |
| S13 | Lesson runner | `LessonRunnerView` | Lesson | Cover | M3 |
| S14 | Teach card | `TeachCardView` | Lesson | In runner | M3 |
| S15 | Result banner | `ResultBanner` | Lesson | In exercise | M3 |
| S16 | Predict the Output (AI for Coding) | `PredictOutputView` | Exercise | In runner | `CONTENT` (AI for Coding unit) |
| S17 | Tap the Part | `TapThePartView` | Exercise | In runner | M2 |
| S18 | Fill the Blank | `FillBlankView` | Exercise | In runner | M4 |
| S19 | Order the Steps | `OrderStepsView` | Exercise | In runner | M4 |
| S20 | Multiple Choice | `MultipleChoiceView` | Exercise | In runner | M2 |
| S21 | Pick the Better Prompt | `PickPromptView` | Exercise | In runner | M4 |
| S22 | Spot the Hallucination (find, diagnose, fix) + Spot the Bug variant | `SpotHallucinationView` | Exercise | In runner | M4 (Explain step: `LIVE`; Spot the Bug variant: `CONTENT`) |
| S23 | Code Review (AI for Coding) | `CodeReviewView` | Exercise | In runner | `CONTENT` (AI for Coding unit) |
| S24 | Hand Fix + code keyboard | `HandFixView`, `CodeKeyboard` | Exercise | In runner | `LATER` |
| S25 | Code X-ray | `CodeXrayView` | Exercise | In runner | `LATER` |
| S26 | Prompt Duel | `PromptDuelView` | Exercise (live) | In runner | `LIVE` |
| S27 | Build Challenge | `BuildChallengeView` | Exercise (live) | In runner | `LATER` |
| S28 | Teach It Back | `TeachItBackView` | Exercise (live) | In runner | `LIVE` |
| S29 | Lesson complete | `LessonCompleteView` | Lesson | In cover | M3 |
| S30 | Checkpoint intro | `CheckpointIntroView` | Checkpoint | Sheet | M5 |
| S31 | Checkpoint result | `CheckpointResultView` | Checkpoint | In cover | M5 |
| S32 | Boss intro | `BossIntroView` | Boss | Sheet | `BOSS` |
| S33 | Boss level run | `LessonRunnerView` (`.boss`), `BossStepTracker` | Boss | Cover | `BOSS` |
| S34 | Daily tab home | `DailyBugView` | Daily | Tab root | `DAILY` |
| S35 | {dailyName} play | `DailyBugPlayView` | Daily | Cover | `DAILY` |
| S36 | {dailyName} result | `DailyBugResultView` | Daily | In cover | `DAILY` |
| S37 | {dailyName} archive | `DailyBugArchiveView` | Daily | Push | `DAILY` |
| S38 | Profile | `ProfileView` | Profile | Tab root | M5 |
| S39b | Plan editor | `PlanEditorView` | Profile | Push | M7 |
| S39c | Plan chat | `PlanChatView` | Profile | Push | M7 |
| S39 | Settings | `SettingsView` | Profile | Push | M5 (reminder rows: `DAILY`) |
| S40 | Paywall | `PaywallView` | Money | Cover | M6 |
| S41 | Spark store | `SparkStoreView` | Money | Sheet | `AI` |
| S42 | Out of hearts | `OutOfHeartsSheet` | Money | Sheet | M6 (sheet without the upgrade button: M3) |
| S43 | Out of {Sparks} | `OutOfSparksSheet` | Money | Sheet | `AI` |
| S44 | Sign in prompt | `SignInPromptView` | Account | Sheet | M5 |
| S45 | Delete account / reset progress | `DeleteAccountView` | Account | Push | M5 |
| S46 | Streak milestone | `StreakMilestoneView` | Celebration | In cover | `POLISH` (rewards logic: `AI`) |
| S47 | {dailyName} share card | `DailyBugShareCard` | Share | Rendered image | `DAILY` |
| S48 | Streak share card | `StreakShareCard` | Share | Rendered image | `POLISH` |
| S49 | Streak widget (small) | `StreakWidget` | Widget | Home Screen | `DAILY` |
| S50 | {dailyName} widget (medium) | `DailyBugWidget` | Widget | Home Screen | `DAILY` |
| S51 | Offline banner | `OfflineBanner` | Global | Overlay | M5 |
| S52 | Error state | `ErrorStateView` | Global | Inline | M3 |
| S53 | Empty states | `PlaceholderContent` | Global | Inline | `POLISH` |
| S54 | Build the Prompt | `BuildPromptView` | Exercise | In runner | M4 |
| S55 | Predict What the AI Will Say | `PredictAIView` | Exercise | In runner | M4 |
| | Notification copy | `Notifications` service | Global | System | `DAILY` (trial ending: M6) |

Total: 58 screens and states (3 of them Later), plus the notification copy table.

---

# Part 4: Product decisions made in this doc (confirm or change)

Each is the simplest option that fits the docs. Mirror the confirmed ones into `00-decisions.md`.

**Path and lessons**
1. **Single path, no track switcher at launch.** The 12 launch units form one path; the track switcher in `10-ios-app.md` waits for a second track.
2. **The checkpoint is the unit gate.** The next unit unlocks when this unit's checkpoint is passed (it unlocks after the unit's last lesson). Boss levels are optional and never gate progress.
3. **Test out completes everything before it.** Passing a future unit's checkpoint marks that unit and every earlier unit complete. Those lessons can be replayed (half XP).
4. **Checkpoints use no hearts.** They are score-based (80%) and can be retried any time.
5. **No "retry your mistakes" round** at the end of a lesson at launch.
6. **Leaving a lesson loses its progress.** Only completed lessons are saved (attempts are still logged).
7. **Out of hearts mid-lesson ends the lesson** unless the learner upgrades or a heart refills while the sheet is open. "Practice without hearts" opens the most recent completed lesson in review mode.
8. **Daily goal is counted in lessons, not XP:** 1, 2, or 3 lessons a day (shown with minutes). Replays and checkpoints count. The {dailyName} does not count toward the goal or streak.
9. **Spot the Hallucination (and Spot the Bug) scoring:** each tier A step costs a heart when wrong; XP is 15 if all steps are right, else 5. Explain adds no XP and never costs a heart.
10. **Recorded outputs after an answer** are shown with the model family and month only, never a vendor or product name (lessons are tool-neutral).
11. **Live exercises never cost hearts.** Teach It Back XP: pass 15, partial 5, fail 0.
12. **Predict the Output is options-only at launch** (no typed output).
13. **"Based on" links open in Safari** (system browser), not an in-app browser.

**Live AI and {Sparks}**
14. **Fallbacks are also used offline and on AI errors**, not only at the cap, always with an honest note and no {Spark} charged.
15. **Out of {Sparks} shows a sheet whose main button is "Use the saved version"**, so a lesson is never blocked and the {Spark} store and paywall still get their moment. (`18-lesson-plan.md` says the fallback runs automatically; this adds the sheet in front of it.)
16. **Fallback shapes:** the Prompt Duel fallback is a Build the Prompt item with the same goal and the recorded output for the learner's chip combination (or the closest recorded one); Teach It Back and the Explain step fall back to "pick the right explanation".
17. **Pool exercises cost {Sparks} as designed** (owner confirmed 2026-12-03): 1 {Spark} each for free users, from the monthly grant for paid. Out of {Sparks}, a free learner can skip the pool item (S43).
18. **The daily free {Sparks} grant is silent** (the pill updates; no toast).
19. **`/me` should include live AI availability** (`liveAI: { available, reason }`) so a capped learner opens straight into the fallback instead of typing a prompt first.
20. **Live calls time out at 20 seconds** and fall back.

**Money**
21. **Paid plan name in copy: "{appName} Pro".** Add `Brand.paidPlanName` so it can change with the brand. Docs never named the paid tier.
22. **Boss free preview = step 1 only** (usually Build the Prompt). Boss levels spend {Sparks} at normal live costs for their Prompt Duel step.
23. **Boss levels unlock when the unit's checkpoint is passed.**
24. **Early access units are visible to free users** as locked nodes with "Free on {date}", tapping opens the paywall.
25. **Standard lifetime replaces the founding card** when founding spots run out; the count line disappears.
26. **New paywall triggers:** `early_access`, `archive`, `profile` (add to the `17-operations.md` list).

**{dailyName}**
27. **Spot the Hallucination days are Find mode only, always have a made-up claim, and submit on tap** (no Check button). Wrong tap: +5 seconds; three wrong taps reveal it (not solved). **Pick the Better Prompt days are one try.** No hearts.
28. **Leaving the {dailyName} doesn't stop the clock.**
29. **Archive replays are untimed**, no XP, no percentile, no share.
30. **Two widgets:** `StreakWidget` (small) and a new `DailyBugWidget` (medium, shows the {dailyName}).
31. **{dailyName} notification at 9:00 AM local**, on by default when notification permission is granted, toggle in Settings. It is separate from the one-per-day streak reminder.
32. **Learned reminder time** = median of the last 7 practice start times minus 30 minutes.

**Accounts**
33. **Sign in prompt timing:** onboarding (skippable), then once after the 3rd completed lesson as a guest, plus Profile and Settings entries.
34. **Signing in to an Apple ID that already has progress merges** using the sync conflict rule (union of completions, max XP).
35. **Sign out clears local data and returns to Welcome.** Welcome has "I already have an account".
36. **Deep link scheme `learn://`** (neutral, never the product name).

**Pivot (2026-12-17)**
37. **Onboarding questions** ask how often and what for the learner uses AI; the "what for" answer picks example wording in the lesson start card and paywall subtitle, and "Coding" shows a one-time note about the AI for Coding unit. Never changes the path.
38. **Internal names stay** (`DailyBugView`, `daily_bugs`, `/daily-bug`, `daily_bug_complete`): copy uses `Brand.dailyPuzzleName`.
39. **Build the Prompt slots hold one chip each**, and its result shows a recorded output.
40. **System Design uses tap-then-tap as the accessible path**, with drag optional.

**Backend gaps this doc assumes** (add to `13-backend-api.md`)
- `GET /daily-bug` and `POST /daily-bug/result` should return the puzzle `number` and its `kind` (`hallucination` or `prompt`).
- `/me` returns streak freezes count, next monthly grant date, and `liveAI` availability.

**Components not in `11-design.md`** (add if confirmed): `AIBadge`, `TextBlock`, `ChatBubble`, `SlotCard`, `RecordedOutputCard`, `ExerciseScaffold`, `SkeletonCodeLines`, `FallbackNote`, `SparkCost`, `OfflineBanner`, `ErrorStateView`, `CelebrationBurst`.

---

# Appendix: Later screens

Moved out of launch on 2026-12-17 (pivot follow-ups in `00-decisions.md`). Kept as written for when they return; they still describe the coding-first app. Not built for launch, and nothing above depends on them.

### S24. Hand Fix and the code keyboard
- **View:** `HandFixView`, component `CodeKeyboard`.
- **Layout:**
  1. Prompt: "Fix line {n}." (or "Find and fix the bug." at higher levels, no highlight).
  2. `CodeBlock` with one editable line (highlighted in error tint when the item highlights it). Other lines read-only.
  3. Text button "Reset line" (restores the original).
  4. `CodeKeyboard` docked above the system keyboard: symbols row `{ } ( ) [ ] ; = " ' < > + - . , ! & |`, then identifier chips (`TokenChip`) from the item's identifiers in scope. Horizontal scroll if they overflow.
  5. Check (in the keyboard toolbar area so it stays visible with the keyboard up).
- **Behavior:** system keyboard with autocorrect, autocapitalization, smart quotes, and smart dashes off. Tapping a chip inserts at the cursor. Grading: normalized match, else the item's tests run in JavaScriptCore (no network, 1 second timeout). While tests run (rare, under 1 second), the Check button shows inline progress.
- **States:** wrong: banner shows the accepted fix as a diff (old line red with minus, new line green with plus, plus icons, never color only). Test timeout: treated as wrong with the explanation "Your fix never finished running. Check for a loop that never ends."
- **A11y:** the editable line is a text field labeled "Line {n}, editable". Symbol keys have spoken names ("open brace", "semicolon"). Chips read "Insert total".

### S25. Code X-ray
- **View:** `CodeXrayView`.
- **Purpose:** watch code run step by step. Not graded.
- **Layout:**
  1. Prompt ("Watch `i` change. Step through the loop.").
  2. `CodeBlock` with the current execution line tinted (accent full row).
  3. Variables panel: two-column table (name, value). A value that changed on this step flashes with accent tint for 0.6 seconds (no flash under Reduce Motion, a "changed" dot instead).
  4. Output console (monospaced, grows as prints happen).
  5. Controls: step back, play/pause, step forward (44pt buttons) and a scrubber `Slider` (step {k} of {total}).
  6. `PrimaryButton` "Continue", enabled after the learner reaches the last step once.
- **XP and hearts:** none. *(decision)*
- **A11y:** stepping announces "Line 4. i is now 2." Slider adjustable action moves one step. Play is disabled under VoiceOver focus changes (steps advance only on demand).

### S27. Build Challenge
- **View:** `BuildChallengeView`, WebView host in `Features/BuildChallenge/` (`ChallengeWebView`, `ChallengeTestRunner`). Cost 3 {Sparks} per attempt. Endpoint `/ai/build`. WKWebView config exactly as `10-ios-app.md`.
- **Layout (input):**
  1. Challenge card: title ("Build a signup form that rejects bad emails."), requirements checklist (unchecked), "Attempt {k} of {max}".
  2. `TextEditor` (600 chars, counter at 500), placeholder "Describe the page you want."
  3. `PrimaryButton` "Build it" + `SparkCost` "3 {Sparks}".
- **Layout (generating):** segmented control "Preview | Code" (disabled), code tab shows HTML streaming in or skeleton lines, status "The AI is building your page...".
- **Layout (built):** segmented control enabled; Preview tab shows the page in the WebView (height ~55% of screen, rounded, bordered); Code tab shows `CodeBlock` read-only with horizontal scroll. `PrimaryButton` "Run checks".
- **Layout (checked):** requirement list with pass/fail per line (icon + text), score "{passed} of {total} checks passed", advisory AI layout note if present labeled "AI opinion, not graded".
  - All pass: success banner, XP "+30 XP" (+10 first try), Continue.
  - Some fail: buttons `PrimaryButton` "Try again" + `SparkCost` (prompt prefilled for editing) and `SecondaryButton` "Move on" (counts as not passed, 0 XP, no heart).
  - Attempts used up: "Move on" only, plus "See a passing prompt" (shows the reference prompt from the challenge).
- **Hearts:** never lost in Build Challenge.
- **Fallback:** pick one of 2 to 3 stored prompts; the stored HTML for it loads and the same real tests run. No attempt limit beyond the stored prompts.
- **States:** WebView test run takes under 2 seconds; the Run checks button shows inline progress. Test script crash: treat as all fail with "The checks couldn't run on this page." and refund nothing (no AI call involved).
- **A11y:** the WebView preview has the label "Preview of your page"; VoiceOver can enter it. Requirement rows read "Rejects invalid emails: passed".
