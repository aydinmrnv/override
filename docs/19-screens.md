# Screens

The screen-by-screen spec for the iOS app. Builders implement screens directly from this doc. If something here disagrees with `00-decisions.md`, the decisions doc wins; flag the conflict to the owner.

Read with: `10-ios-app.md` (structure), `11-design.md` (tokens and components), `05-exercise-types.md` (grading), `08-monetization.md` (money), `14-gamification.md` (streaks, XP, hearts), `17-operations.md` (analytics event list).

## Conventions in this doc

- `{appName}` = `Brand.appName`. `{Sparks}` / `{Spark}` = `Brand.currencyName(for:)`. Never type the product or currency name in a string. All strings go in `Localizable.xcstrings`.
- Prices are never hardcoded. `{annualPrice}`, `{monthlyPrice}`, `{lifetimePrice}`, `{packPrice}` come from RevenueCat `StoreProduct.localizedPriceString` (inside the RevenueCat Paywall, its own price variables). `{annualPerMonth}` is computed from the annual price with the locale's currency format.
- `{n}`, `{streak}`, `{time}` etc. are interpolated values.
- **Paid** means any active entitlement (monthly, annual, trial, founding or standard lifetime). **Free** means no entitlement. **Guest** means an anonymous Supabase session (not signed in with Apple). Guests can be free or paid.
- Analytics names come from the event list in `17-operations.md`. Events marked *(new)* are not in that list yet; add them there when the screen ships. Properties never contain text the learner typed.
- Copy has no em dashes and no emoji in lesson text. Light emoji are allowed only in notifications and share text (none are required).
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
        │   │   ├── LessonCompleteView / CheckpointResultView / QuickCheckResultView ... inside the same cover
        │   │   ├── StreakMilestoneView ............... inside the same cover
        │   │   ├── OutOfHeartsSheet .................. sheet (medium)
        │   │   ├── OutOfSparksSheet .................. sheet (medium)
        │   │   ├── PaywallView ....................... fullScreenCover (nested)
        │   │   └── GlossarySheet ..................... sheet (medium, large)
        │   ├── CheckpointIntroView / BossIntroView .. sheet (large)
        │   ├── QuickCheckIntroView .................. sheet (large); the run uses LessonRunnerView (.quickCheck)
        │   ├── StreakDetailSheet, HeartsSheet ....... sheet (medium)
        │   └── SparkStoreView ....................... sheet (large)
        ├── Daily: NavigationStack(DailyBugView)
        │   ├── DailyBugPlayView ..................... fullScreenCover
        │   │   └── DailyBugResultView ............... inside the same cover
        │   └── DailyBugArchiveView .................. push (paid)
        └── Profile: NavigationStack(ProfileView)
            ├── SettingsView ......................... push
            │   ├── OnboardingQuestionsView (redo) ... push
            │   └── DeleteAccountView ................ push
            ├── SparkStoreView ....................... sheet (large)
            └── PaywallView .......................... fullScreenCover
Global: SignInPromptView (sheet, medium), share sheet (system ShareLink), OfflineBanner (overlay)
```

| Presentation | Use for | Rule |
|---|---|---|
| Push (`NavigationLink`) | Drill-down inside a tab: Settings, Delete account, Daily Bug archive | Back button, swipe back |
| `fullScreenCover` | Anything that takes over: lessons, Daily Bug play, paywall, onboarding | Has its own close button. Never stack two covers except paywall over a lesson. |
| Sheet (detents) | Short decisions and info: out of hearts or Sparks, sign in prompt, glossary, streak and hearts info, Spark store, checkpoint, quick check, and boss intros | Drag indicator visible, swipe to dismiss allowed |
| Popover | `LessonStartCard` on a path node | `.presentationCompactAdaptation(.popover)` |
| `confirmationDialog` / `alert` | Quit lesson, sign out, purchase errors | System styling |

- Never show a sheet on top of a sheet. If a sheet needs to open another flow (for example `OutOfSparksSheet` to `SparkStoreView`), dismiss the first, then present the next.
- Deep links (widget, notifications) use the neutral URL scheme `learn://` (never the product name): `learn://path`, `learn://lesson/{lessonId}`, `learn://daily`, `learn://daily/play`, `learn://paywall`. A deep link that arrives during a lesson waits until the lesson cover closes.

## 1.2 Global UI rules

### Top bar stats (Learn tab only)
- `HomeView` shows three `StatPill`s in the toolbar area, leading to trailing: streak, {Sparks}, hearts. They wrap to a column at accessibility sizes (existing `ViewThatFits` pattern).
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
- **Live AI shows progress, never a blank wait:** code streaming in line by line, or `SkeletonCodeLines` (3 to 8 shimmering lines, static under Reduce Motion) plus one status line ("The AI is writing..."). After 8 seconds add "Still working. Hang on." After 20 seconds, cancel and fall back (see "Live AI rules" before S26).
- Network-only screens (Daily Bug, Spark store, paywall prices, archive) show skeleton cards, not spinners.
- Buttons that wait on a purchase or network call show an inline progress view inside the button and disable it.

### Feedback
- Correct: success haptic (via `Haptics`), `ResultBanner` in success style, XP ticks up. Wrong: error haptic, gentle shake of the chosen option (none under Reduce Motion), calm banner.
- Sound is off by default. When on, the same three moments play short sounds (correct, wrong, complete).
- Celebrations are under 2 seconds, skippable with a tap, and become fades under Reduce Motion.

### Accessibility baseline (every screen)
- Every control has a VoiceOver label; images are hidden unless they carry meaning.
- Result changes are announced with `AccessibilityNotification.Announcement` ("Correct. Nice. You caught it.").
- Layout reflows at `.accessibility5`: horizontal stacks become vertical, code wraps to horizontal scroll inside `CodeBlock` only.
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
| `CodeBlock` | Yes | No | All exercise screens, teach cards, Daily Bug. Modes: read-only, tappable (single/multi), highlight, blanks, editable line, X-ray current line |
| `OptionCard` | Yes | No | Predict the Output, Multiple Choice, diagnose and fix steps, verdicts, plan cards (styled variant) |
| `TokenChip` | Yes | No | Fill the Blank word bank, Prompt Duel chip builder, identifier chips on the code keyboard |
| `ResultBanner` | Yes | No | Every graded exercise |
| `PathNode` | Yes | No | `HomeView` path. States: locked, available, current, complete, skipped, checkpoint, boss, early access |
| `ProgressHeader` | Yes | No | `LessonRunnerView`, `DailyBugPlayView` (timer variant) |
| `AIBadge` | No (from `02-brand.md`) | No | Next to AI-written code ("AI wrote this") and AI speech. Two styles: `.teacher`, `.confident` |
| `ExerciseScaffold` | No | No | Shared layout for exercise screens: prompt, content, answer area, bottom button |
| `SkeletonCodeLines` | No | No | Live AI loading |
| `FallbackNote` | No | No | Small note on live exercises running in fallback mode |
| `SparkCost` | No | No | Cost label on live AI buttons ("1 {Spark}") |
| `CodeKeyboard` | No (in `10-ios-app.md`) | No | Later: Hand Fix, Spot the Bug typed fix (not in launch scope) |
| `OfflineBanner` | No | No | Tab roots |
| `PlaceholderContent` | No | Yes (app) | Empty states. Rename to `EmptyStateView` when M10 polish lands (optional) |
| `ErrorStateView` | No | No | Full-area errors with Retry |
| `CelebrationBurst` | No | No | Lesson complete, milestone (fade under Reduce Motion) |
| `PathStatusCard` | No | No | Shared card for `StreakStatusCard`, `StartPointCard`, `PrerequisiteSuggestionCard` on `HomeView`: icon, text, up to two buttons, close button |

`AIBadge` styles: `.teacher` is a neutral outline badge with the label "AI"; `.confident` is a filled accent badge with "AI" and the caption "AI wrote this". Final treatment comes from the design issue (open question 4 in `00-decisions.md`).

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
  1. App icon (64pt), `{appName}` in `.largeTitle`.
  2. Headline: "The AI writes code. You catch its mistakes."
  3. Spacer.
  4. `PrimaryButton` "Start".
  5. Text button "I already have an account".
- **States:**
  - Default.
  - Returning user taps "I already have an account": Sign in with Apple sheet (system). Success with existing progress: restore progress. If the account has setup answers (`setupCompletedAt` is set), mark onboarded and go to `HomeView`. If it has none (`setupCompletedAt` is null, for example an account created before the setup questions existed), go to S3 first (skipping S2), then mark onboarded and go to `HomeView` (S4 to S6 are skipped). Success with no server progress: continue onboarding at S2. Failure or cancel: stay.
  - Offline: "I already have an account" shows inline "Connect to sign in." Start works offline.
- **Actions:** Start goes to S2. Sign in as above.
- **Analytics:** `app_open` (is_first_open), `onboarding_step` (step: `welcome`).
- **A11y:** order: name, headline, Start, sign in. Icon hidden.

### S2. First puzzle
- **View:** `FirstPuzzleView` (wraps `SpotTheBugView` in Find mode with a bundled, very easy item, no hearts, no XP shown).
- **Purpose:** win in under 60 seconds.
- **Entry:** S1 Start.
- **Layout:**
  1. Progress bar.
  2. `AIBadge(.confident)` + line: "Trust me, this works."
  3. Prompt: "Tap the line with the bug."
  4. `CodeBlock` (tappable, 4 to 6 lines).
  5. Text button "Looks correct" (present but the item has a bug).
  6. `PrimaryButton` "Check" (disabled until a line is selected).
- **States:**
  - Correct: `ResultBanner` success, AI line "Ok fine. That was a bug.", Continue.
  - Wrong: banner explains, highlights the right line, button "Try again" (no heart lost). Second wrong: reveal, Continue.
- **Actions:** Continue goes to S3.
- **Copy:** correct title "Nice. You caught it."; wrong title "Not quite. Look again."
- **Analytics:** `onboarding_step` (step: `first_puzzle`, answer: `correct`/`wrong`), `exercise_answer` (lesson_id: `onboarding`).
- **A11y:** same as `SpotTheBugView` (S22).

### S3. Quick questions
- **View:** `OnboardingQuestionsView` (five pages, one question each). Folder `Features/Onboarding/`. Pure logic (`SetupAnswers`, `LearnerProfile`, `ToolFamily`, the rule below) lives in LearnKit (issue #113).
- **Purpose:** collect the setup answers and the daily goal, place the learner on a learner profile (start unit and quick check offers, `04-curriculum.md`) and a tool family (examples only). Saved on the device first, then sent with `PATCH /me` (queued if offline). Guests work the same way.
- **Entry:** S2 Continue. S1 sign in that restored progress but found no setup answers (all five pages, page 1 has no back). Also Settings "Redo setup" (pages 1 to 4 only, see S57).
- **Layout (each page):** progress bar, question in `.title3` semibold, optional one-line hint in `.subheadline` secondary, 3 to 5 `OptionCard`s, `PrimaryButton` "Continue" (disabled until a choice). Tapping a card selects it; no auto-advance (avoids accidental taps). Back (system back button) returns to the previous page with its answer kept, except on page 1 (S2 can't be undone).
- **Questions** (option keys in brackets are the stored values; fields `shippedLevel`, `gitLevel`, `aiTools`, `buildGoal` in `12-data-models.md`, "Setup answers and learner profile", sent with `PATCH /me` together with `learnerProfile` and `toolFamily`):
  1. "Have you shipped something?" Single choice. "Never" [`never`] / "A prototype only I use" [`prototype`] / "Something real people use" [`realUsers`].
  2. "Git?" Hint: "The tool that saves versions of your code." Single choice. "Never heard of it" [`neverHeard`] / "The AI does it for me" [`aiDoesIt`] / "I use it myself" [`usesIt`].
  3. "Which AI tools do you use?" Hint: "Pick all that apply." Multi-select. "AI chat" [`chat`] / "App builders (Lovable, Bolt, Replit, v0)" [`appBuilder`] / "AI editors (Cursor, Windsurf)" [`aiEditor`] / "Terminal agents (Claude Code, Codex)" [`terminalAgent`] / "None yet" [`none`]. "None yet" is exclusive: selecting it clears the others, and selecting any other option clears it. Continue needs at least one selection. Tool names are lesson content, not brand strings: they live in the String Catalog like any other copy and never use `Brand`.
  4. "What do you want to build?" Single choice. "A website" [`website`] / "A mobile app" [`mobileApp`] / "A tool for my work" [`workTool`] / "A product with logins and payments" [`product`].
  5. "Pick a daily goal." Unchanged: "1 lesson a day (about 5 min)" / "2 lessons a day (about 10 min)" / "3 lessons a day (about 15 min)". Default selected: 1 lesson.
- **Learner profile rule** (first matching row wins; computed on the device when page 4 is answered, stored as `learnerProfile`):

| # | Shipped (page 1) | Git (page 2) | AI tools (page 3) | Profile | Start unit |
|---|---|---|---|---|---|
| 1 | `realUsers` | `usesIt` | includes `aiEditor` or `terminalAgent` | Shipper (`shipper`) | `u09` Databases |
| 2 | `prototype` or `realUsers` | any | any | Builder (`builder`) | `u02` Anatomy of an app |
| 3 | `never` | any | any | Starter (`starter`) | `u01` What the AI is actually doing |

  - Page 4 (what to build) never changes the profile or the start unit. It is stored for later use (for example choosing boss level projects) and analytics.
  - A Shipper needs all three signals because their start unit skips Git (`u05`), the UI, and how apps talk. Someone who ships real things but answers "Never heard of it" or "The AI does it for me" for Git, or uses only chat and app builders, is a Builder and starts at `u02`.
- **Tool family rule** (stored as `toolFamily`, changes examples only in `u04`, `u05`, and `u12`, never which lessons run):

| AI tools (page 3) | Tool family |
|---|---|
| Includes `aiEditor` or `terminalAgent` | Editor and terminal (`editorAndTerminal`) |
| Anything else (`chat`, `appBuilder`, `none`) | App builder (`appBuilder`) |

- **Start unit and quick check offers** come from the unit graph, not from extra rules here: the start unit is the first unit on the path whose `skippableBy` does not list the learner's profile, and every unit before it is offered as a quick check (S54). With the launch graph this gives the start units in the table above.
- **States:**
  - Offline: everything works; the `PATCH /me` call is queued.
  - Returning learner who restored progress on S1: S3 runs if the account has no setup answers (`setupCompletedAt` is null), and is skipped if it has them (see S1). After page 5 such a learner goes to `HomeView`, not S4. The daily goal page shows the restored goal preselected. Units already completed or skipped stay as they are, as with Redo setup (S57).
  - No learner profile yet (`learnerProfile` is null, which only happens before S3 is saved, for example if the app is closed mid S3 after a restore): the path planner treats the learner as a Starter (start unit `u01`, no quick check offers, no start point card) and the tool family as App builder. Nothing is sent to the server for this fallback. Because S1 routes such learners back to S3, and `hasOnboarded` stays false until S3 is saved, the fallback is a safety net, not a normal state.
- **Actions:** Continue on page 5 saves the answers, profile, tool family, and daily goal, then goes to S4.
- **Analytics:** `onboarding_step` (step: `shipped` / `git` / `ai_tools` / `build_goal` / `daily_goal`, answer: option key; for `ai_tools` the selected keys joined with commas in the order listed above). `learner_profile_set` *(new)* (profile, tool_family, source: `onboarding`) when page 4 is confirmed.
- **A11y:** the question is a header and the hint is read after it. Single-choice cards are buttons with the `.isSelected` trait. Multi-select cards on page 3 are toggles: VoiceOver reads "AI editors, Cursor, Windsurf, selected" / "not selected", and the page has the hint "Pick all that apply." Choosing "None yet" announces "Other choices cleared." when it clears selections. Cards grow with Dynamic Type (text wraps, no truncation) and keep 44pt minimum height.

### S4. Notification primer
- **View:** `NotificationPrimerView`.
- **Purpose:** explain before the system prompt.
- **Layout:** bell symbol, title "Want a nudge?", body "We'll remind you once a day if your streak is at risk, and when a new Daily Bug drops.", `PrimaryButton` "Turn on reminders" (triggers system prompt), text button "Not now".
- **States:** permission already decided (reinstall): skip this step.
- **Actions:** either button goes to S5. "Turn on" requests `.alert, .sound, .badge`. If granted, streak reminder is on (7pm until learned) and Daily Bug notification is on.
- **Analytics:** `onboarding_step` (step: `notifications`, answer: `granted`/`denied`/`skipped`).

### S5. Save progress
- **View:** `OnboardingSignInView` (uses the same content as `SignInPromptView`, S44, laid out full screen).
- **Layout:** title "Save your progress", body "Sign in with Apple to keep your streak and progress on every device.", `SignInWithAppleButton` (system, follows color scheme), text button "Continue as guest".
- **States:** offline: Apple button disabled with "Connect to sign in."; guest continues. Error: inline "That didn't work. Try again or continue as guest."
- **Analytics:** `onboarding_step` (step: `sign_in`, answer: `apple`/`guest`), `sign_in` on success.

### S6. Onboarding paywall
- `PaywallView` with trigger `onboarding` (S40). Pushed as the last step, not a cover. "Continue for free" is visible without scrolling. Any exit leads to S7.
- Skip this step for users who are already paid (restored via sign in).

### S7. Land on the path
- `RootView` switches to tabs, Learn selected. The first lesson of the learner's start unit (S3) is `current`, and the path scrolls to it.
- **Starter:** the start unit is `u01`, so the path looks as before: the current node's `LessonStartCard` opens automatically once.
- **Builder and Shipper:** `StartPointCard` (S8, layout item 3) shows above the path, and the current node's `LessonStartCard` does not auto-open (one thing at a time). The card is the S7 entry to quick checks.
- **Analytics:** `onboarding_complete` (duration_s).

---

## Learn tab

### S8. Path (home)
- **View:** `HomeView` (existing, Learn tab root). Subviews: `PathUnitHeader`, `PathNode`, `StreakStatusCard`, `PathStatsBar`. Folder `Features/Home/`.
- **Purpose:** show where you are and the next thing to do.
- **Entry:** Learn tab, end of onboarding, closing any lesson, `learn://path`.
- **Layout:**
  1. Stats bar (streak, {Sparks}, hearts), see 1.2.
  2. `OfflineBanner` (when offline).
  3. One status card at a time, in this priority (each dismissible with a close button, 44pt):
     - `StreakStatusCard` (only when relevant): streak lost or freeze used (copy below).
     - `PrerequisiteSuggestionCard` (S56): the learner struggled in a unit.
     - `StartPointCard` (Builder and Shipper, until dismissed or until every unit before the start point is completed or skipped): "You start at Unit {n}: {unit title}." / "The units before it are open. Take a quick check to skip one, or play it any time." Buttons: `PrimaryButton` "Start Unit {n}" (opens the current node's `LessonStartCard`) and `SecondaryButton` "See earlier units" (scrolls to Unit 1). After Redo setup (S57) it shows again with the new start unit.
  4. Daily goal strip: "Today: 1 of 2 lessons" with a small progress ring. Done: "Goal done. Streak safe."
  5. Scrolling path. For each unit:
     - `PathUnitHeader`: "Unit {n}", unit title, one-line description, progress ("4 of 8"). Units before the start point that are not completed or skipped add a "Before your start point" tag and a `SecondaryButton` "Quick check" (opens `QuickCheckIntroView`, S54). Skipped units show a "Skipped" tag instead of the progress count.
     - Lesson nodes in a gentle zigzag, then the checkpoint node, then the boss node.
  6. Early access units at the end (see states).
- **Node states (`PathNode`):**

| State | Look | Tap |
|---|---|---|
| Locked | Muted, lock glyph | Small popover "Finish the lesson before this one." |
| Available | Normal look, no ring. Lessons in units before the start point that haven't been played | `LessonStartCard` with Start (normal lesson, full XP, hearts as usual) |
| Current | Accent, larger, pulsing ring (static under Reduce Motion) | `LessonStartCard` with Start |
| Skipped | Muted fill with a skip glyph (`forward.end` style). Unplayed lessons in a skipped unit | `LessonStartCard` with Start (a first play: normal lesson, full XP, hearts as usual) |
| Complete | Check glyph | `LessonStartCard` with Replay (half XP) |
| Checkpoint | Flag glyph. Tappable even when locked (test out) | `CheckpointIntroView` |
| Boss | Distinct shape, crown-free (use a "flag.checkered" style glyph), lock for free | `BossIntroView` |
| Early access (paid) | Normal states + "Early access" tag on the unit header | As normal |
| Early access (free) | Locked with "Free on {date}" on the unit header | `PaywallView` (trigger `early_access`) |
| Not downloaded | Cloud glyph on the unit header | Tap a node: download with progress on the node, then open |

- **Which node is current:** the first lesson, in path order at or after the start unit, that is not completed and whose unit is not completed or skipped. There is only one current node. Lessons in units before the start point are `available` (or complete or skipped), never locked. A unit after the start point unlocks when the unit before it is completed or skipped (`04-curriculum.md`). A unit that has any progress is never shown locked, even if the start point moved (S57).
- **States:**
  - First time: auto-scroll to the current node; `LessonStartCard` opens once for Starters (S7).
  - Returning: scroll to the current node on appear, not on every tab switch.
  - Offline + unit not downloaded: tapping shows "Connect to download this unit." on the node popover.
  - Pack download failed: unit header shows "Couldn't download. Tap to retry."
  - 0 hearts (free): nodes stay tappable; Start opens `OutOfHeartsSheet` instead of the lesson. Replay is always allowed.
  - Everything complete: last node is followed by "You've finished every unit. New ones land soon." (`PlaceholderContent`).
- **`StreakStatusCard` copy:**
  - Freeze used: "A streak freeze saved your {streak} day streak."
  - Streak lost: "Your streak reset. Start a new one today." Button "Start a lesson" (opens current node).
- **Analytics:** `streak_lost` (when the lost card first shows), `streak_freeze_used` (when the freeze card first shows), `start_point_card_tap` *(new)* (button: `start` / `earlier_units` / `dismiss`). Node taps are not tracked.
- **A11y:** each node is a button: "Lesson 3, Reading a diff, complete. Replay." / "Lesson 4, Undo, current." / "Lesson 2, Commits, skipped. Double tap to play." / "Checkpoint, Unit 6, locked. Double tap to test out." The "Quick check" button reads "Quick check, Unit 2. Skip this unit if you already know it." `StartPointCard` is one container: its text, then its two buttons. Unit headers are headers (rotor navigation by unit). The zigzag is visual only; reading order is top to bottom.

### S9. Lesson start card
- **View:** `LessonStartCard` (popover from a node).
- **Layout:** lesson title, "Lesson {n} of {total}", "About {m} min", the lesson's main exercise types as small labels (for example "Spot the Bug", "Prompt Duel"), a {Sparks} hint if the lesson has live AI ("Uses up to 3 {Sparks}"), `PrimaryButton` "Start" or "Replay (half XP)".
- **States:** free with 0 hearts: button "Start" still shown; tapping opens `OutOfHeartsSheet`. Replay never needs hearts.
- **Actions:** Start or Replay opens `LessonRunnerView` (cover) in mode `.lesson` or `.replay`.
- **A11y:** popover gets focus on open; Start is the last element.

### S10. Streak detail
- **View:** `StreakDetailSheet` (medium detent). Entry: streak pill, Profile streak card.
- **Layout:** big number "{streak} day streak", line "Longest: {longest}", this week as 7 day dots (done, frozen, missed, today), freezes "Streak freezes: {n}" with explanation, next milestone "Next milestone: 30 days".
- **Copy (freezes):** free: "You earn a freeze at 7 and 30 days. A freeze saves your streak on a missed day."; paid: "You get 2 freezes every month. They're used automatically."
- **A11y:** each day dot reads "Monday, done" / "Tuesday, frozen".

### S11. Hearts info
- **View:** `HeartsSheet` (medium). Entry: hearts pill.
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
- **Modes:** `.lesson`, `.replay` (half XP, no hearts lost), `.review` (a replay started from the out of hearts flow; same rules as replay), `.checkpoint` (no hearts, see S30), `.quickCheck` (no hearts, no XP, see S54), `.boss` (see S33).
- **Purpose:** run a sequence of teach cards and exercises, one per screen.
- **Entry:** `LessonStartCard`, `StreakStatusCard`, `OutOfHeartsSheet` ("Practice without hearts"), `CheckpointIntroView`, `QuickCheckIntroView` (mode `.quickCheck`, S54), `BossIntroView`, `learn://lesson/{id}`.
- **Layout:**
  1. `ProgressHeader`: close button (leading, "xmark"), progress bar (teach cards and exercises both count as steps), hearts (free, mode `.lesson` only; hidden for paid, replay, checkpoint).
  2. Mode tag under the header when not a normal lesson: "Replay: half XP", "Practice: no hearts", "Checkpoint {n} of {total}", "Quick check {n} of {total}".
  3. Current step view (teach card or exercise view) inside `ExerciseScaffold`.
  4. Bottom: `PrimaryButton` (Check, then Continue in the `ResultBanner`).
- **Flow rules:**
  - Steps are in the order the lesson JSON lists them. Teach cards appear before each new idea, anywhere in the lesson.
  - Wrong answers are not re-queued at launch (no "retry the misses" round). *(decision, see Part 4)*
  - Live exercises check {Spark} balance and live AI availability when the step appears (see "Live AI rules").
  - Hearts (free, `.lesson` mode): a wrong graded answer removes one heart after the banner shows. When hearts reach 0, Continue on that banner opens `OutOfHeartsSheet`. Leaving from there ends the lesson without saving it.
  - Steps that are never graded (teach card, Code X-ray, Prompt Duel judgment) never cost hearts.
  - Progress is saved only when the lesson completes. Attempts (`exercise_attempts`) are queued as they happen.
- **Close button:** `confirmationDialog`: title "Quit this lesson?", message "You'll lose your progress in this lesson.", buttons "Keep going" (cancel role, default), "Quit" (destructive). Skip the dialog on the first step if nothing was answered.
- **States:**
  - Loading: none (content is local). If the pack is missing (deleted cache), show `ErrorStateView` "This lesson needs a quick download." with Download (online) or "Connect to download this lesson." (offline).
  - Paywall over the lesson (from out of hearts or {Sparks}): on purchase success, dismiss paywall and resume on the same step with hearts refilled (unlimited).
  - App backgrounded: the session stays in memory; nothing is timed except Daily Bug.
- **Struggling count:** in `.lesson` and `.replay` modes the session counts wrong graded answers (each wrong step of Spot the Bug counts once). The count feeds the struggling rule (S56) when the lesson ends, completed or not. Checkpoints, quick checks, boss levels, and review mode don't count.
- **End:** after the last step, the cover's content transitions to `LessonCompleteView` (S29), `CheckpointResultView` (S31), or `QuickCheckResultView` (S55).
- **Analytics:** `lesson_start` (lesson_id, is_replay), `lesson_quit` (lesson_id, exercise_index), `hearts_empty` (lesson_id).
- **A11y:** close button "Quit lesson". Progress bar "Step 4 of 12". Hearts "3 hearts left". On each new step, VoiceOver focus moves to the prompt.

### S14. Teach card
- **View:** `TeachCardView`.
- **Purpose:** introduce one idea in under 20 seconds.
- **Layout:** `AIBadge(.teacher)` with "AI" only (no "AI wrote this" unless code is AI-written), title (`.title3` semibold), body (max 3 short sentences, glossary terms underlined), optional `CodeBlock` (read-only, with optional highlighted line), optional "Based on {source}" link, `PrimaryButton` "Got it".
- **States:** none beyond default. No hearts, no XP.
- **Analytics:** `teach_card_view` (lesson_id, card_id).
- **A11y:** title is a header. Highlighted code line reads "Line 2, highlighted: ...".

### S15. Result banner (state of every graded exercise)
- **View:** `ResultBanner` (component), slides up from the bottom over the answer area. Code stays visible above it.
- **Layout:**
  1. Icon (checkmark or xmark) + title.
  2. Explanation (max 2 short sentences). Wrong answers also highlight the relevant code line in the exercise above.
  3. Row of text buttons: "Explain differently" (always; on-device model if available, else `altExplanation`), "Based on {source}" (if `basedOn` exists; opens in Safari).
  4. AI reaction line with `AIBadge(.confident)` on AI exercise types ("Ok fine. That was a bug.").
  5. `PrimaryButton` "Continue".
- **Copy (rotate, keep short):** correct titles: "Nice. You caught it.", "Correct.", "Exactly."; wrong titles: "Not quite.", "Close, but no."; XP chip: "+10 XP" (replay: "+5 XP").
- **States:** "Explain differently" tapped: the explanation text crossfades to the alternate; the button becomes "Show original". On-device generation shows a 1 line shimmer (never more than 2 seconds; else use `altExplanation`).
- **A11y:** announcement on appear: "Correct. {title}. {explanation}" or "Incorrect. ...". Focus lands on the title. Continue is reachable as the last element.

---

## Exercise screens

All exercise views take `(item, onAnswer)` per `10-ios-app.md` and call pure grading in `LearnKit/Grading`. Views never decide correctness. Shared layout via `ExerciseScaffold`:

1. Prompt (`.title3` semibold, max 2 lines at default size).
2. Content (code is the hero: takes the most space).
3. Answer area (options, chips, keyboard).
4. `PrimaryButton` "Check", disabled until an answer exists.

XP and hearts follow `14-gamification.md` unless a section says otherwise. Every exercise fires `exercise_answer` (type, lesson_id, correct, duration_ms, is_fallback).

### S16. Predict the Output
- **View:** `PredictOutputView`.
- **Layout:** prompt "What does this print?", `CodeBlock` read-only (max ~12 lines), 3 to 4 `OptionCard`s with monospaced output text (an `Error` option is styled the same as others).
- **States:** selected option (accent outline); correct (option gets success tint + check); wrong (chosen option error tint + xmark, correct option success tint).
- **Copy:** prompt variants "What does this print?", "What's in `total` at the end?"
- **A11y:** options read the output literally with quotes spelled: "Option B: quote 22 quote". Code is read before options.

### S17. Tap the Line
- **View:** `TapTheLineView`.
- **Layout:** prompt (for example "Tap the line that makes the counter start at 1."), `CodeBlock` tappable single-select.
- **States:** selected line (accent outline + subtle fill, selection haptic); result highlights the correct line (success) and the chosen wrong line (error).
- **A11y:** each line is a button "Line 3: count equals 1". Selected trait on the selection.

### S18. Fill the Blank
- **View:** `FillBlankView`.
- **Layout:** prompt, `CodeBlock` with inline blank slots, word bank of `TokenChip`s below (wrapping flow layout).
- **Behavior:** tap a chip to fill the first empty blank (or the focused blank). Tap a filled blank to send its token back. Check enabled when all blanks are filled.
- **A11y:** blanks read "Blank 1 of 2, empty" / "Blank 1, filled with await". Chips are buttons "Insert await". Custom rotor not needed.

### S19. Order the Steps
- **View:** `OrderStepsView`.
- **Layout:** prompt, ordered answer list (numbered slots) on top, shuffled pool below. Items are code lines (monospaced) or plain steps.
- **Behavior:** tap a pool item to append it to the answer; tap an answer item to return it. Drag to reorder within the answer list is also supported. Check enabled when all items are placed.
- **A11y:** tap-to-place is the accessible path (drag is optional). Answer items read "Step 2: git add". Accessibility actions "Move up", "Move down" on answer items.

### S20. Multiple Choice
- **View:** `MultipleChoiceView`.
- **Layout:** prompt (concept question), optional `CodeBlock`, 2 to 4 `OptionCard`s (plain text).
- **States and A11y:** as S16.

### S21. Pick the Better Prompt
- **View:** `PickPromptView`.
- **Layout:** goal card ("Goal: a button that counts clicks and resets at 10."), 2 to 3 prompt cards (`OptionCard`, body text, quotes styled as a chat bubble), Check.
- **Result:** the banner names what made the winner better (constraints, example, context). The winning card shows small labels on the phrases that mattered.
- **A11y:** cards read "Prompt A: ..." in full.

### S22. Spot the Bug
- **View:** `SpotTheBugView`. Sub-steps: `.find`, `.diagnose`, `.fix`, `.explain`. The item decides which steps run (difficulty ramp); `.explain` is live AI.
- **Purpose:** the core loop: check the AI's work.
- **Layout:**
  1. `AIBadge(.confident)` "AI wrote this" + the AI's line ("Trust me, this works.").
  2. Step prompt.
  3. `CodeBlock` (mode depends on step).
  4. Answer area for the step.
  5. Check.
- **Steps:**

| Step | Prompt | Answer area | Graded by |
|---|---|---|---|
| Find | "Tap the line with the bug." | Tappable code + text button "Looks correct" (no-bug twist) | Line index (or "no bug") |
| Diagnose | "What's wrong with line {n}?" | 3 to 4 `OptionCard`s (taxonomy-based) | Option |
| Fix | "Pick the fix." | 2 to 4 `OptionCard`s with a code fix or a follow-up prompt. (Later: a "Type it" toggle that opens `CodeKeyboard` on the bug line.) | Option |
| Explain (live, 1 {Spark}) | "In one sentence, why does it break?" | Text field (300 chars max, counter at 250+) | AI against the stored explanation (`/ai/explain-bug`) |

- **Twists:**
  - No bug: "Looks correct" is the right answer. Banner: "Right. This one was fine. Checking is still the job."
  - Two bugs: Find becomes multi-select; prompt "Tap both lines with bugs." Check enabled with 2 selected.
  - "Trust me" pushback: after the learner taps the right line and presses Check, before grading, the AI says "That line is fine. Trust me." with two buttons "You're right" and "No, it's a bug". "No, it's a bug" is correct. Shown only on items flagged `pushback`.
- **Hearts and XP:** each step is graded on its own Check. A wrong step costs 1 heart (free, lesson mode), shows the right answer, and the next step starts from the right answer. XP: 15 if every step is right, 5 if some steps were wrong. *(decision)* The Explain step adds no XP of its own and never costs a heart.
- **Explain step states:** see "Live AI rules". Result shows pass / partial / fail with the missing idea and one-sentence correction (same UI as S28 result). Fallback: "Pick the best explanation" with 3 `OptionCard`s built from the reference explanation and misconceptions (graded locally).
- **Copy:** AI caught: "Ok fine. That was a bug."; AI right (no bug): "Told you."
- **Analytics:** `exercise_answer` per step (type: `spotTheBug.find` etc.), `ai_request` (kind `explain_bug`).
- **A11y:** "AI wrote this" is read once before the code. Pushback buttons get focus when they appear, with an announcement "The AI disagrees."

### S23. Code Review
- **View:** `CodeReviewView`.
- **Layout:**
  1. PR card: `AIBadge(.confident)` "AI wrote this", PR title (headline), description "What the AI says it does" (2 to 3 lines, expandable), file name label.
  2. `CodeBlock` (read-only until a non-approve verdict is chosen; then tappable single-select).
  3. Verdict row: four `OptionCard`s in a 2x2 grid: "Approve", "Bug", "Security issue", "Overcomplicated".
  4. When the verdict is not Approve, a prompt appears above the code: "Tap the problem line."
  5. Check (enabled when verdict chosen, plus a line when needed).
- **Grading:** verdict and problem line must both match. One heart max per exercise.
- **Copy:** approve correct: "Good call. Ship it."; AI reaction when caught: "Ok, fair. I'll fix it before merging."
- **A11y:** verdict grid becomes a single column at accessibility sizes. After choosing a non-approve verdict, announce "Now tap the problem line" and move focus to the first code line.

### S24. Hand Fix and the code keyboard (Later)
- **Status:** cut from launch on 2026-12-04 (see `00-decisions.md`, "Concept-first adaptive path"). Kept here for when it returns.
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

---

## Live AI rules (apply to S22 Explain, S26, S27, S28, S33)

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
- **Purpose:** see the gap between what you asked and what you meant.
- **Layout (input phase):**
  1. Goal card: "Goal: {goal}".
  2. Input: easier levels show a chip builder (tap `TokenChip`s to assemble a prompt; the assembled prompt shows in a bubble above). Harder levels show a `TextEditor` (400 chars, counter appears at 350), placeholder "Tell the AI what to build."
  3. `PrimaryButton` "Send to the AI" + `SparkCost`.
- **Layout (response phase):**
  1. The learner's prompt (collapsed bubble).
  2. `AIBadge(.confident)` "AI wrote this" + `CodeBlock` (code streams in, or `SkeletonCodeLines` until it arrives).
  3. "What the AI guessed:" list of assumptions (max 4).
  4. The AI's check question (`matchesIntentQuestion`) with two `OptionCard`s "Yes, that's what I meant" / "No, that's not it".
- **Layout (reveal phase, after answering):** prompt score as 5 dots (filled = score) with text "Prompt score: 3 of 5", "A clearer prompt:" `betterPrompt` in a bubble, XP chip "+16 XP", `PrimaryButton` "Continue".
- **Grading:** none for correctness; never costs a heart. XP = 10 + 2 x score.
- **Fallback:** the learner picks one of 2 to 3 stored prompts (chips layout); the stored response for that prompt plays through the same response and reveal phases.
- **Copy:** loading "The AI is writing..."; AI line when the score is 5: "Nothing to guess. Nice prompt."
- **A11y:** score reads "Prompt score 3 out of 5". New phase content is announced ("The AI's code is ready").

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

### S28. Teach It Back
- **View:** `TeachItBackView`. Cost 1 {Spark}. Endpoint `/ai/teach-back`.
- **Layout:**
  1. Question ("Explain in one or two sentences why this loop never stops.").
  2. `CodeBlock` read-only (if the item has code).
  3. `TextEditor` (300 chars, counter at 250), placeholder "In your own words..."
  4. `PrimaryButton` "Check with the AI" + `SparkCost`.
- **Grading state:** the button shows inline progress; a skeleton result card appears below.
- **Result card:** `AIBadge(.teacher)` + verdict: "Nailed it." (pass), "Almost." (partial), "Not yet." (fail). Then "Missing: {missingIdea}" (partial or fail), the one-sentence correction, and a disclosure "Show a model answer" (reference explanation). Continue.
- **Hearts and XP:** never costs a heart. XP: pass 15, partial 5, fail 0. *(decision)*
- **Fallback:** "Which explanation is right?" with 3 `OptionCard`s (reference explanation + 2 misconceptions), graded locally, normal static XP (10).
- **A11y:** the verdict is announced. Text editor has a label equal to the question.

---

## Lesson complete, checkpoints, boss levels

### S29. Lesson complete
- **View:** `LessonCompleteView` (inside the lesson cover). Variants: `.lesson`, `.replay`, `.boss`, `.unitComplete` (added when the lesson completes a unit).
- **Layout (in order, one celebration moment under 2 seconds, tap to skip):**
  1. Title: "Lesson complete" (boss: "Boss level beaten"; unit: "Unit {n} complete").
  2. Three stat tiles: XP earned (ticks up, includes bonuses with labels "+10 lesson", "+10 perfect"), accuracy ("92%"), time ("4:12").
  3. Streak row (only if this lesson met today's goal for the first time): flame animates from {old} to {new}, "Streak: {streak} days".
  4. Daily goal ring: "Today: 2 of 2 lessons. Goal done."
  5. Unit complete only: "+10 {Sparks}" chip.
  6. AI reaction line with `AIBadge(.confident)`: perfect "I couldn't sneak a single bug past you."; good "You caught most of my bugs. I'll try harder."; rough "Tough one. Replays are half XP and free of hearts."
  7. `PrimaryButton` "Continue".
- **Replay variant:** tag "Replay: half XP"; no perfect bonus; streak and goal still count.
- **After Continue (in order, each only if it applies):** `StreakMilestoneView` (S46), then `SignInPromptView` (S44, guests, after the 3rd completed lesson, once), then the cover closes and the path scrolls to the next node, which pulses once.
- **Analytics:** `lesson_complete` (lesson_id, is_replay, accuracy, duration_s, xp), `streak_extended` (length) when the streak grows.
- **A11y:** one announcement summarizing: "Lesson complete. 120 XP. 92 percent. Streak 8 days." Stat tiles are one combined element each.

### S30. Checkpoint intro
- **View:** `CheckpointIntroView` (sheet, large). Entry: checkpoint node (locked or not).
- **Layout:**
  1. Flag glyph, title "Unit {n} checkpoint".
  2. Body (normal): "{count} questions from the whole unit. Get 80% right to pass."
  3. Body (test out, node is ahead of the learner): "Already know this? Pass to skip this unit."
  4. Facts row: "About {m} min", "No hearts needed", "Retry any time".
  5. `PrimaryButton` "Start checkpoint"; `SecondaryButton` "Not now".
- **States:** early access unit (free): never reached (paywall first). Pack not downloaded: Start downloads first (progress in the button).
- **Run:** `LessonRunnerView` mode `.checkpoint`: progress "Question {k} of {total}", no hearts, `ResultBanner` as normal.
- **Analytics:** none here (result event on S31).

### S31. Checkpoint result
- **View:** `CheckpointResultView` (inside the lesson cover).
- **Layout (pass):** title "Checkpoint passed", score "{right} of {total} ({pct}%)", XP earned, test out only: "Unit {n} skipped." (saved as unit progress `status` `skipped` with `skip_method` `testOut`, synced as a `unitSkips` event), `PrimaryButton` "Continue" (next unit's first lesson becomes current).
- **Layout (fail):** title "Not this time", "{right} of {total} ({pct}%). You need 80%.", list of the concepts missed (max 3, from item concepts), `PrimaryButton` "Try again", `SecondaryButton` "Back to the path". Normal (not test out) fail also suggests "Replay lesson {n}" for the weakest concept.
- **Analytics:** `checkpoint_result` (unit_id, score, passed, is_test_out).
- **A11y:** result announced with the percentage.

### S32. Boss intro
- **View:** `BossIntroView` (sheet, large). Entry: boss node.
- **Layout:**
  1. Title: the project ("Build a tip calculator"), subtitle "Unit {n} boss level".
  2. Steps list (3 to 6): each a row with the step type and goal ("Ask the AI for the layout", "Review its pull request", "Fix the rounding bug").
  3. Cost line: "Uses about {k} {Sparks}." (sum of live step costs).
  4. Paid: `PrimaryButton` "Start".
  5. Free: `PrimaryButton` "Try the first step free"; footnote "The full boss level is part of {appName} Pro." *(paid plan name is a decision, see Part 4)*
- **States:** locked (unit checkpoint not passed): rows shown, button disabled with "Pass the Unit {n} checkpoint to unlock." Already beaten: "Play again" (half XP).
- **Analytics:** none here.

### S33. Boss level run
- **View:** `LessonRunnerView` mode `.boss` with `BossStepTracker` under the `ProgressHeader` (a row of step dots with the current step title).
- **Rules:** steps are normal exercise screens (often live: Prompt Duel, Build Challenge, then Spot the Bug or Code Review on the AI's output). Live steps follow "Live AI rules". Paid users have unlimited hearts.
- **Free preview:** only the first step runs (per `18-lesson-plan.md` it is usually a Build Challenge, so it follows "Live AI rules": {Sparks} or fallback; no hearts lost). After its result, Continue opens `PaywallView` (trigger `boss`). Purchase: continue to step 2 in place. Close: the cover closes, preview progress is not saved.
- **End:** `LessonCompleteView` variant `.boss`.
- **Analytics:** `boss_step_result` (unit_id, step, passed) per step; `paywall_view` (trigger `boss`).

## Adaptive path (quick checks, struggling, redo setup)

Added by issue #109 for the concept-first adaptive path (`04-curriculum.md`, "Learner profiles and start points"). Folder `Features/Path/` for the cards, `Features/QuickCheck/` for S54 and S55. Path rules (start unit, quick check offers, prerequisites) are pure functions in LearnKit (`PathPlanner`, issue #113).

### S54. Quick check intro
- **View:** `QuickCheckIntroView` (sheet, large).
- **Purpose:** let a learner prove they know a unit before their start point and skip it.
- **Entry:** "Quick check" on a `PathUnitHeader` (S8) for a unit before the start point that is not completed or skipped; `StartPointCard` "See earlier units" leads to those headers. Units at or after the start point never offer a quick check (test out through the checkpoint is the way to skip them, S30).
- **Layout:**
  1. Glyph (`forward.end` style), title "Quick check: Unit {n}", subtitle: the unit title.
  2. Body: "5 questions from this unit. Get 4 right to skip it."
  3. Facts row: "About 2 min", "No hearts needed", "Retry any time".
  4. Concepts list: "Covers: {concept}, {concept}, {concept}" (the unit's first 3 `concepts`).
  5. `PrimaryButton` "Start quick check"; `SecondaryButton` "Not now".
- **Items:** 5 items drawn at random from the static graded items of the unit's checkpoint lesson (`checkpointLessonId`): never teach cards, pool references, or live steps. Each attempt is a fresh draw. The pipeline checks that every unit with a non-empty `skippableBy` has at least 5 such items in its checkpoint.
- **Run:** `LessonRunnerView` mode `.quickCheck`: progress "Question {k} of 5", no hearts (free learners at 0 hearts can still take it), no XP, `ResultBanner` as normal (no XP chip). Quitting uses the normal quit dialog and saves nothing.
- **States:**
  - Pack not downloaded: Start downloads first (progress in the button); offline: button disabled with "Connect to download this unit."
  - Unit already skipped or completed: never shown (the button is gone from the header).
- **Actions:** Start opens the runner (dismiss the sheet first, then present the cover). Not now dismisses.
- **Analytics:** `quick_check_start` *(new)* (unit_id) on Start.
- **A11y:** title is a header; the facts row reads as one element ("About 2 minutes. No hearts needed. Retry any time."). Start is the last element.

### S55. Quick check result
- **View:** `QuickCheckResultView` (inside the lesson cover).
- **Pass rule:** 4 or 5 correct out of 5 (80%). Pure function in LearnKit (issue #113); the 80% boundary is tested.
- **Layout (pass):**
  1. Check glyph, title "Unit {n} skipped".
  2. "{right} of 5 correct."
  3. Body: "You can still play its lessons any time."
  4. `PrimaryButton` "Continue" (closes the cover; the unit header shows "Skipped" and its unplayed lessons show the skipped state).
- **Layout (fail):**
  1. Title "Not quite".
  2. "{right} of 5 correct. You need 4 to skip."
  3. Concepts missed (max 3, from the wrong items' `concepts`).
  4. `PrimaryButton` "Play Unit {n}" (closes the cover and opens the unit's first unplayed lesson's `LessonStartCard`); `SecondaryButton` "Back to the path".
- **What a pass saves:** unit progress `status` `skipped` with `skip_method` `quickCheck` (`12-data-models.md`, "Unit progress status"), synced as a `unitSkips` event through `POST /progress/sync`. No XP, no {Sparks}, and it doesn't count toward the daily goal or streak (`14-gamification.md`). Attempts are logged as usual. A failed quick check saves nothing but the attempts.
- **States:**
  - Offline at the result: same layout. A pass is saved locally first and the `unitSkips` event is queued for the next sync; the path shows the unit as skipped right away.
  - Sync later rejects the skip (`rejectedUnitSkips`, `13-backend-api.md`; only possible after a client bug): the app drops the event and keeps the local skip; no message to the learner.
  - Pass on a unit that became completed or skipped meanwhile (for example on another device): the server ignores the event; the result screen still shows the pass.
  - Fail: nothing is saved but the attempts; "Play Unit {n}" works offline (content is local once downloaded).
- **Celebration:** none beyond the success haptic (it is a placement step, not a win).
- **Analytics:** `quick_check_result` *(new)* (unit_id, correct, total, passed).
- **A11y:** result announced: "Unit 2 skipped. 4 of 5 correct." or "Not quite. 3 of 5 correct. You need 4 to skip." Focus lands on the title.

### S56. Prerequisite suggestion (struggling)
- **View:** `PrerequisiteSuggestionCard` (a `PathStatusCard` on `HomeView`, S8 layout item 3).
- **Purpose:** when a learner struggles in a unit, point them to the unit it builds on.
- **Struggling rule:** a lesson in `.lesson` or `.replay` mode ends (completed, quit, or ended at 0 hearts) with **3 or more wrong graded answers** (S13 "Struggling count"). Then the app looks at the lesson's unit `prerequisites` (`12-data-models.md`) in listed order and picks the first one the learner has not played through: not every one of its lessons is completed in `lesson_progress`. This reads lesson progress, not the unit `status`, because a skipped unit stays `skipped` even after all its lessons are played (`12-data-models.md`, "Unit progress status"). So a skipped unit with unplayed lessons, a unit never played, and a partly played unit all count; a skipped unit whose lessons were all played later does not. If there is one, the card shows the next time the path appears. If every prerequisite was played through, or the unit has none, nothing shows.
- **Limits:** at most one suggestion per unit, ever: tapping either button or the close button marks it as shown. Only one status card shows at a time (S8 priority).
- **Layout:** icon (`lightbulb`), text "Stuck on {unit title}? It builds on Unit {m}: {prerequisite title}.", `PrimaryButton` "Try Unit {m}" (scrolls to that unit and opens the `LessonStartCard` of its first unplayed lesson), `SecondaryButton` "Keep going" (dismisses).
- **States:** the suggested unit has `status` `skipped` (and, by the rule above, lessons not yet played): the card text adds "You skipped it, so a quick review could help." Offline: same (content is local).
- **Analytics:** `prerequisite_suggested` *(new)* (unit_id, suggested_unit_id) when the card first shows; `prerequisite_suggestion_tap` *(new)* (unit_id, suggested_unit_id, action: `try` / `dismiss`).
- **A11y:** one container read in order: text, then buttons. The close button reads "Dismiss suggestion". No announcement (it is not a result).

### S57. Redo setup
- **View:** `OnboardingQuestionsView` in redo mode (push from Settings, "Redo setup").
- **Purpose:** re-answer the setup questions and move the start point.
- **Layout:** pages 1 to 4 of S3 (no daily goal page; the daily goal has its own Settings row), with the current answers preselected. Same layout and rules as S3. The last page's button reads "Save".
- **Behavior on Save:** recompute the learner profile and tool family (S3 rules), save locally, `PATCH /me` with the full set of setup answers (queued if offline), pop back to Settings, and show the inline confirmation "Your path now starts at Unit {n}." under the row. Completed and skipped units stay as they are. The current node moves by the S8 rule. Units with any progress never become locked. If the profile changed and the new start unit has units before it, `StartPointCard` shows again.
- **States:** back from page 1 without saving: nothing changes. Unchanged answers: Save still works and changes nothing.
- **Analytics:** `learner_profile_set` *(new)* (profile, tool_family, source: `redo`) on Save.
- **A11y:** as S3. The confirmation is announced.

---

## Daily tab

Folder `Features/DailyBug/`. The tab root is the existing `DailyBugView`.

### S34. Daily tab home
- **View:** `DailyBugView`.
- **Layout:**
  1. Navigation title "Daily".
  2. `OfflineBanner` when offline.
  3. Today card:
     - Unsolved: "Daily Bug #{number}", date, "One bug. Everyone gets the same one. How fast can you catch it?", `PrimaryButton` "Start" (timer note: "The clock starts when the code appears.").
     - Solved: "Caught in {time}", "Top {pct}%" (or "Calculating..." until the backend replies), `SecondaryButton` "Share", "Next bug in {hh:mm}" countdown.
     - Not solved (revealed): "Today's bug got away.", "Next bug in {hh:mm}", Share hidden.
  4. Streak line: "Daily Bugs don't count toward your streak. Lessons do." (first visit only, small). *(decision)*
  5. Archive section header "Past bugs":
     - Paid: last 7 bugs as rows (number, date, your time or "Not played"), "See all" pushes `DailyBugArchiveView`.
     - Free: one locked row "The archive is part of {appName} Pro." Tap: `PaywallView` (trigger `archive`).
- **States:**
  - Loading: skeleton today card (no spinner).
  - Offline with today's bug cached (prefetched at midnight by the widget timeline or app launch): Start works; result posts later; percentile shows "We'll rank you when you're back online."
  - Offline, nothing cached: `PlaceholderContent` "Connect to get today's bug."
  - Error: `ErrorStateView` "Today's bug didn't load." Retry.
- **Analytics:** none on view.
- **A11y:** today card is a container; Start is its primary action. Countdown updates are not announced (static label refreshed each minute).

### S35. Daily Bug play
- **View:** `DailyBugPlayView` (fullScreenCover). Entry: Start, `learn://daily/play` (widget and notification).
- **Rules:** a Spot the Bug item in Find mode only. Timer starts when the code renders. Wrong tap: "+5s" penalty floats from the timer, line shakes (no shake under Reduce Motion), no hearts lost. Three wrong taps: the bug is revealed, result is "not solved". "Looks correct" is not offered (Daily Bugs always have a bug). *(decision)*
- **Layout:** `ProgressHeader` timer variant (close button, timer "0:14", monospaced digits), `AIBadge(.confident)` "AI wrote this" + "Trust me, this works.", prompt "Tap the line with the bug.", `CodeBlock` tappable. No Check button: tapping a line submits (selection haptic, then result). *(decision: speed matters)*
- **Close:** dialog "Leave the Daily Bug?" "Your time keeps running." *(the timer runs from first view; leaving does not reset it; result counts only when solved)*
- **End:** content transitions to `DailyBugResultView`.
- **Analytics:** `daily_bug_complete` fires on the result (S36).
- **A11y:** the timer is not announced every second; VoiceOver users hear "Timer started" once. Lines are buttons; double tap submits. Wrong taps announce "Not that line. 5 seconds added."

### S36. Daily Bug result
- **View:** `DailyBugResultView` (inside the play cover).
- **Layout:**
  1. Solved: "Caught in {time}". Not solved: "Got away this time."
  2. Percentile: "Top {pct}%" (from `POST /daily-bug/result`), skeleton line while waiting; offline: "We'll rank you when you're back online."
  3. The code with the bug line highlighted + explanation (2 sentences), "Based on" link.
  4. XP: "+20 XP" (solved only).
  5. `PrimaryButton` "Share" (solved) opens the share sheet with `DailyBugShareCard` (S47). Not solved: no share.
  6. `SecondaryButton` "Done".
- **Analytics:** `daily_bug_complete` (solved, time_ms, percentile), `share_tap` (kind `daily_bug`).
- **A11y:** announcement "Caught in 14 seconds. Top 12 percent."

### S37. Daily Bug archive (paid)
- **View:** `DailyBugArchiveView` (push).
- **Layout:** list grouped by month: row = "#{number}", date, your result ("14s", "Got away", or "Not played"). Tap a row: `DailyBugPlayView` in archive mode (untimed, no percentile, no XP, no share).
- **States:** loading skeleton rows; error `ErrorStateView`; empty (first day): `PlaceholderContent` "Past bugs show up here from tomorrow."
- **Backend:** `GET /daily-bug/archive` (paid; `NOT_ENTITLED` opens the paywall, trigger `archive`).
- **Analytics:** none.

---

## Profile and Settings

Folder `Features/Profile/`.

### S38. Profile
- **View:** `ProfileView` (existing tab root).
- **Layout:**
  1. Header: display name, or "Guest" with `SecondaryButton` "Save your progress" (opens `SignInPromptView`). Toolbar gear button "Settings" (push `SettingsView`).
  2. Stats grid (2x2 `StatTile`s): current streak, longest streak, total XP, lessons completed.
  3. Streak calendar: current month grid, done days filled, frozen days with a snowflake glyph, today outlined. Swipe or arrows for previous months (6 months back).
  4. {Sparks} card: balance; free: "Free {Sparks} refill to 10 every day."; paid: "{monthly} {Sparks} every month. Next grant {date}." Button "Get more" (opens `SparkStoreView`).
  5. Streak freezes: "{n} streak freezes ready."
  6. Plan card: free: "{appName} Pro: unlimited hearts, more {Sparks}, boss levels." `PrimaryButton` "See plans" (paywall, trigger `profile` *(new trigger value)*); trial: "Free trial ends {date}" + "Manage"; paid: plan name, "Renews {date}" or "Lifetime", "Manage subscription" (system `manageSubscriptionsSheet`; hidden for lifetime).
- **States:** loading: local values render immediately; server values (Sparks, plan) show last cached and refresh silently. Offline: same, with `OfflineBanner`.
- **Analytics:** none on view.
- **A11y:** stat tiles read "Current streak, 12 days". Calendar days read "December 3, done". Gear is "Settings".

### S39. Settings
- **View:** `SettingsView` (push, `Form`).
- **Sections and rows:**

| Section | Row | Control | Default | Notes |
|---|---|---|---|---|
| Learning | Daily goal | Picker: 1, 2, 3 lessons | From onboarding | `PATCH /me` |
| Learning | Redo setup | Button, with the current profile as detail text ("Builder") | | Push `OnboardingQuestionsView` in redo mode (S57) |
| Reminders | Streak reminder | Toggle | On if permission granted | Fires only if today's goal isn't done |
| Reminders | Reminder time | Picker: "Automatic" or a custom time | Automatic | Automatic row shows "Around {time}" once learned, else "7:00 PM" |
| Reminders | Daily Bug | Toggle | On if permission granted | Fires 9:00 AM local *(decision)* |
| Reminders | (footer when permission denied) | Button "Turn on notifications in Settings" | | Opens `UIApplication.openNotificationSettingsURLString` |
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
     - `archive`: "Replay every past Daily Bug."
     - others: none.
  4. Benefits (4 rows, icon + text): "Unlimited hearts", "{monthly} {Sparks} a month for live AI", "Boss levels for every unit", "2 streak freezes a month, the Daily Bug archive, and early access".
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
  3. "What costs {Sparks}": Prompt Duel 1, Teach It Back 1, Explain a bug 1, Build Challenge 3 per try.
  4. Three pack rows: "150 {Sparks}", "500 {Sparks}", "1,500 {Sparks}", each with a price button `{packPrice}`. Small label "Bought {Sparks} never expire."
  5. Free only: `SecondaryButton` "Get {monthly} {Sparks} a month with {appName} Pro" (paywall, trigger `sparks`).
- **States:** loading skeleton rows; products failed: "Packs couldn't load." Retry. Purchasing: that row's button shows progress. Success: RevenueCat completes the purchase and the backend credits the pack from RevenueCat's webhook. The app shows "Adding your {Sparks}..." and polls `GET /sparks` (every 2s, up to 30s) until the balance rises; after that: "Your {Sparks} are on the way. They'll appear shortly." Failed: alert as in S40.
- **Analytics:** `spark_pack_purchase` (product_id).
- **A11y:** price buttons read "Buy 500 {Sparks} for 2 dollars 99".

### S42. Out of hearts
- **View:** `OutOfHeartsSheet` (sheet, medium). Entry: losing the last heart (on Continue), Start with 0 hearts.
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
- **View:** `OutOfSparksSheet` (sheet, medium). Entry: a live step or a pool item (Spot the Bug, Code Review: 1 {Spark} for free users) appears and the balance is below its cost, or a call returns `OUT_OF_SPARKS`.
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
  2. Body: "This deletes your progress, streak, XP, {Sparks}, and Daily Bug history. It can't be undone."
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
  1. `CelebrationBurst` (fade under Reduce Motion), big flame with "{streak}".
  2. Title: 7 "A full week.", 30 "30 days. That's a habit.", 100 "100 days. Seriously impressive."
  3. Rewards: "+{20|50|150} {Sparks}"; free at 7 and 30: "+1 streak freeze".
  4. `PrimaryButton` "Share" (share sheet with `StreakShareCard`).
  5. `SecondaryButton` "Continue".
- **Analytics:** `streak_milestone` (length), `share_tap` (kind `milestone`).
- **A11y:** announcement "{streak} day streak. Plus 50 {Sparks}."

### S47. Daily Bug share card
- **View:** `DailyBugShareCard` (rendered with `ImageRenderer` at 1080 x 1350, shared as image + text through `ShareLink`).
- **Card layout:** `{appName}` wordmark, "Daily Bug #{number}", big "Caught in {time}", "Top {pct}%" (omitted if unknown), a 5-line blurred code silhouette (no spoilers, no real code), footer with the App Store URL text.
- **Share text:** "{appName} Daily Bug #{number}: caught in {time}. Top {pct}%. Can you beat it? {appStoreURL}"
- **Rules:** always renders in dark style for contrast in feeds. Never includes the bug, the answer, or the user's name.

### S48. Streak share card
- **View:** `StreakShareCard` (same rendering and size).
- **Card layout:** wordmark, flame, "{streak} day streak", line "Learning to read, judge, and fix AI code.", footer URL.
- **Share text:** "{streak} days in a row learning to catch the AI's bugs with {appName}. {appStoreURL}"

---

## Widgets

Target `LearnWidgets`. Data via the App Group (`SharedContainer`). Links only `Brand` and `DesignSystem`. Timeline refresh at local midnight and on `WidgetCenter.reloadAllTimelines()` after lessons and Daily Bug results.

### S49. Streak widget (small)
- **View:** `StreakWidget` / `StreakWidgetView` (existing), `.systemSmall`.
- **Layout:** flame + "{streak}" large, "day streak", status line: goal done "Done today"; not done "Keep it going"; streak 0 "Start a streak".
- **Tap:** `learn://path`.
- **States:** no data yet (fresh install): "Start a streak". Placeholder: redacted.
- **A11y:** "12 day streak, done today".

### S50. Daily Bug widget (medium)
- **View:** `DailyBugWidget` / `DailyBugWidgetView`, `.systemMedium`. *(new widget kind; the small family stays the streak)*
- **Layout:** left: streak block as S49. Right: "Daily Bug #{number}" and either "Unsolved. Tap to play." with a 3-line code teaser (first 3 lines of today's code, no highlight), or "Caught in {time}" + "Top {pct}%".
- **Tap:** unsolved `learn://daily/play`, solved `learn://daily`.
- **States:** today's item not prefetched (offline since yesterday): "New bug ready. Open to play."
- **Analytics:** `notification_open` is not used; widget opens are counted through `app_open` only.
- **A11y:** "Daily Bug 42, unsolved. 12 day streak."

---

## Notifications copy

Local notifications only at launch (`Services/Notifications.swift`). The system shows the app name, so copy never includes it. Max one streak reminder per day.

| Kind | When | Title | Body | Opens |
|---|---|---|---|---|
| Streak reminder (streak > 0) | Learned time (median of last 7 practice times, minus 30 min) or 7:00 PM fallback, only if today's goal isn't done | "Your streak misses you." | "One lesson keeps your {streak} day streak going." | `learn://path` |
| Streak reminder (streak 0) | Same | "Got 5 minutes?" | "One short lesson starts a new streak." | `learn://path` |
| Streak at risk, freeze ready | Same, if a freeze is available | "Your streak misses you." | "You have a freeze, but a lesson is better." | `learn://path` |
| Daily Bug | 9:00 AM local, if enabled and today's bug is unsolved | "Today's bug is live." | "Can you catch it faster than everyone else?" | `learn://daily/play` |
| Trial ending | 2 days before the trial ends (scheduled at purchase from the `pro` entitlement's expiration date in RevenueCat `CustomerInfo`) | "Your free trial ends in 2 days." | "After that it's {annualPrice}/year. Manage it any time in Settings." | `learn://path` |

- Reminders are rescheduled on app launch, lesson complete, and settings change. Completing the goal cancels today's reminder.
- **Analytics:** `notification_open` (kind: `streak`, `daily_bug`, `trial_end`).

---

## Error, offline, and empty states

### S51. Offline banner
- **View:** `OfflineBanner`. See 1.2. Copy: "You're offline. Lessons still work." Icon `wifi.slash`. Announced once when it appears.

### S52. Error state
- **View:** `ErrorStateView(title:message:retry:)`. Icon, title, one sentence, `SecondaryButton` "Try again". Used for full-area failures (Daily Bug load, archive, lesson pack missing, products).
- **Copy pattern:** title says what didn't happen ("Today's bug didn't load."), message says what to do ("Check your connection and try again."). Never show raw errors or codes.

### S53. Empty states
Use `PlaceholderContent` (existing).

| Where | Title | Message |
|---|---|---|
| Path, everything complete | "All caught up" | "You've finished every unit. New ones land soon." |
| Daily archive, first day | "No past bugs yet" | "Past bugs show up here from tomorrow." |
| Daily, offline and nothing cached | "No connection" | "Connect to get today's bug." |
| Profile calendar, new user | (no card) | Calendar shows today outlined only |
| Spark store, products failed | "Packs couldn't load" | "Check your connection and try again." |

---

# Part 3: Screen inventory

Milestones: M2 CodeView + exercises, M3 lesson runner, M3b adaptive concept-first path, M4 first unit, M5 path + accounts, M6 purchases, M7 onboarding, and the launch milestones added in planning round 2:

| Code | Milestone |
|---|---|
| `AI` | AI backend + {Sparks} (gate, ledger, caps, Spark store, out of {Sparks}) |
| `LIVE` | Live AI exercises (Prompt Duel, Build Challenge, Teach It Back, Spot the Bug Explain, fallbacks) |
| `BOSS` | Boss levels + Code X-ray |
| `Later` | After launch (Hand Fix, code keyboard, Spot the Bug typed fix) |
| `DAILY` | Daily Bug, widgets, notifications |
| `POLISH` | Design and polish (celebrations, share cards, empty and error states, accessibility pass) |

| # | Screen | View | Flow | Presentation | Milestone |
|---|---|---|---|---|---|
| S1 | Welcome | `WelcomeView` | Onboarding | Root swap | M7 |
| S2 | First puzzle | `FirstPuzzleView` | Onboarding | Push | M7 |
| S3 | Quick questions (setup questions) | `OnboardingQuestionsView` | Onboarding | Push | M3b (screens, issue #116), placed in the onboarding flow in M7 |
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
| S16 | Predict the Output | `PredictOutputView` | Exercise | In runner | M2 |
| S17 | Tap the Line | `TapTheLineView` | Exercise | In runner | M2 |
| S18 | Fill the Blank | `FillBlankView` | Exercise | In runner | M4 |
| S19 | Order the Steps | `OrderStepsView` | Exercise | In runner | M4 |
| S20 | Multiple Choice | `MultipleChoiceView` | Exercise | In runner | M4 |
| S21 | Pick the Better Prompt | `PickPromptView` | Exercise | In runner | M4 |
| S22 | Spot the Bug (find, diagnose, fix) | `SpotTheBugView` | Exercise | In runner | M4 (Explain step: `LIVE`, typed fix: Later) |
| S23 | Code Review | `CodeReviewView` | Exercise | In runner | M4 |
| S24 | Hand Fix + code keyboard | `HandFixView`, `CodeKeyboard` | Exercise | In runner | Later |
| S25 | Code X-ray | `CodeXrayView` | Exercise | In runner | `BOSS` |
| S26 | Prompt Duel | `PromptDuelView` | Exercise (live) | In runner | `LIVE` |
| S27 | Build Challenge | `BuildChallengeView` | Exercise (live) | In runner | `LIVE` |
| S28 | Teach It Back | `TeachItBackView` | Exercise (live) | In runner | `LIVE` |
| S29 | Lesson complete | `LessonCompleteView` | Lesson | In cover | M3 |
| S30 | Checkpoint intro | `CheckpointIntroView` | Checkpoint | Sheet | M5 |
| S31 | Checkpoint result | `CheckpointResultView` | Checkpoint | In cover | M5 |
| S32 | Boss intro | `BossIntroView` | Boss | Sheet | `BOSS` |
| S33 | Boss level run | `LessonRunnerView` (`.boss`), `BossStepTracker` | Boss | Cover | `BOSS` |
| S34 | Daily tab home | `DailyBugView` | Daily | Tab root | `DAILY` |
| S35 | Daily Bug play | `DailyBugPlayView` | Daily | Cover | `DAILY` |
| S36 | Daily Bug result | `DailyBugResultView` | Daily | In cover | `DAILY` |
| S37 | Daily Bug archive | `DailyBugArchiveView` | Daily | Push | `DAILY` |
| S38 | Profile | `ProfileView` | Profile | Tab root | M5 |
| S39 | Settings | `SettingsView` | Profile | Push | M5 (reminder rows: `DAILY`) |
| S40 | Paywall | `PaywallView` | Money | Cover | M6 |
| S41 | Spark store | `SparkStoreView` | Money | Sheet | `AI` |
| S42 | Out of hearts | `OutOfHeartsSheet` | Money | Sheet | M6 (sheet without the upgrade button: M3) |
| S43 | Out of {Sparks} | `OutOfSparksSheet` | Money | Sheet | `AI` |
| S44 | Sign in prompt | `SignInPromptView` | Account | Sheet | M5 |
| S45 | Delete account / reset progress | `DeleteAccountView` | Account | Push | M5 |
| S46 | Streak milestone | `StreakMilestoneView` | Celebration | In cover | `POLISH` (rewards logic: `AI`) |
| S47 | Daily Bug share card | `DailyBugShareCard` | Share | Rendered image | `DAILY` |
| S48 | Streak share card | `StreakShareCard` | Share | Rendered image | `POLISH` |
| S49 | Streak widget (small) | `StreakWidget` | Widget | Home Screen | `DAILY` |
| S50 | Daily Bug widget (medium) | `DailyBugWidget` | Widget | Home Screen | `DAILY` |
| S51 | Offline banner | `OfflineBanner` | Global | Overlay | M5 |
| S52 | Error state | `ErrorStateView` | Global | Inline | M3 |
| S53 | Empty states | `PlaceholderContent` | Global | Inline | `POLISH` |
| S54 | Quick check intro | `QuickCheckIntroView` | Adaptive path | Sheet | M3b |
| S55 | Quick check result | `QuickCheckResultView` | Adaptive path | In cover | M3b |
| S56 | Prerequisite suggestion | `PrerequisiteSuggestionCard` | Adaptive path | Card on path | M3b (logic), card on the M5 path |
| S57 | Redo setup | `OnboardingQuestionsView` (redo) | Profile | Push | M3b |
| | Notification copy | `Notifications` service | Global | System | `DAILY` (trial ending: M6) |

Total: 57 screens and states, plus the notification copy table.

---

# Part 4: Product decisions made in this doc (confirm or change)

Each is the simplest option that fits the docs. Mirror the confirmed ones into `00-decisions.md`.

**Path and lessons**
1. **Single path, no track switcher at launch.** The 12 launch units (`04-curriculum.md`) form one path; the track switcher in `10-ios-app.md` waits for a second track.
2. **The checkpoint is the unit gate.** The next unit unlocks when this unit's checkpoint is passed (it unlocks after the unit's last lesson). Boss levels are optional and never gate progress.
3. **Test out skips only that unit.** Passing a unit's checkpoint (80%) marks that unit as skipped (see `04-curriculum.md`, "Learner profiles and start points"). Earlier units stay as they are: open, offered as quick checks if they come before the start point, and never blocking. A skipped unit's lessons can still be played any time.
4. **Checkpoints use no hearts.** They are score-based (80%) and can be retried any time.
5. **No "retry your mistakes" round** at the end of a lesson at launch.
6. **Leaving a lesson loses its progress.** Only completed lessons are saved (attempts are still logged).
7. **Out of hearts mid-lesson ends the lesson** unless the learner upgrades or a heart refills while the sheet is open. "Practice without hearts" opens the most recent completed lesson in review mode.
8. **Daily goal is counted in lessons, not XP:** 1, 2, or 3 lessons a day (shown with minutes). Replays and checkpoints count. Daily Bug does not count toward the goal or streak.
9. **Spot the Bug scoring:** each step costs a heart when wrong; XP is 15 if all steps are right, else 5. Explain adds no XP and never costs a heart.
10. **Code X-ray gives no XP** and costs no hearts. Continue unlocks after reaching the last step once.
11. **Live exercises never cost hearts.** Teach It Back XP: pass 15, partial 5, fail 0.
12. **Predict the Output is options-only at launch** (no typed output).
13. **"Based on" links open in Safari** (system browser), not an in-app browser.

**Live AI and {Sparks}**
14. **Fallbacks are also used offline and on AI errors**, not only at the cap, always with an honest note and no {Spark} charged.
15. **Out of {Sparks} shows a sheet whose main button is "Use the saved version"**, so a lesson is never blocked and the {Spark} store and paywall still get their moment. (`18-lesson-plan.md` says the fallback runs automatically; this adds the sheet in front of it.)
16. **Fallback shapes:** Prompt Duel and Build Challenge fallbacks let the learner pick one of 2 to 3 stored prompts with stored AI output (Build still runs the real tests); Teach It Back and the Explain step fall back to "pick the right explanation".
17. **Pool exercises cost {Sparks} as designed** (owner confirmed 2026-12-03): 1 {Spark} each for free users, from the monthly grant for paid. Out of {Sparks}, a free learner can skip the pool item (S43).
18. **The daily free {Sparks} grant is silent** (the pill updates; no toast).
19. **`/me` should include live AI availability** (`liveAI: { available, reason }`) so a capped learner opens straight into the fallback instead of typing a prompt first.
20. **Live calls time out at 20 seconds** and fall back.

**Money**
21. **Paid plan name in copy: "{appName} Pro".** Add `Brand.paidPlanName` so it can change with the brand. Docs never named the paid tier.
22. **Boss free preview = step 1 only** (often a live Build Challenge, using {Sparks} or its fallback like any live step). Boss levels spend {Sparks} at normal live costs.
23. **Boss levels unlock when the unit's checkpoint is passed.**
24. **Early access units are visible to free users** as locked nodes with "Free on {date}", tapping opens the paywall.
25. **Standard lifetime replaces the founding card** when founding spots run out; the count line disappears.
26. **New paywall triggers:** `early_access`, `archive`, `profile` (add to the `17-operations.md` list).

**Daily Bug**
27. **Daily Bug is Find mode only, always has a bug, and submits on tap** (no Check button). Wrong tap: +5 seconds; three wrong taps reveal it (not solved). No hearts.
28. **Leaving Daily Bug doesn't stop the clock.**
29. **Archive replays are untimed**, no XP, no percentile, no share.
30. **Two widgets:** `StreakWidget` (small) and a new `DailyBugWidget` (medium).
31. **Daily Bug notification at 9:00 AM local**, on by default when notification permission is granted, toggle in Settings. It is separate from the one-per-day streak reminder.
32. **Learned reminder time** = median of the last 7 practice start times minus 30 minutes.

**Accounts**
33. **Sign in prompt timing:** onboarding (skippable), then once after the 3rd completed lesson as a guest, plus Profile and Settings entries.
34. **Signing in to an Apple ID that already has progress merges** using the sync conflict rule (union of completions, max XP).
35. **Sign out clears local data and returns to Welcome.** Welcome has "I already have an account".
36. **Deep link scheme `learn://`** (neutral, never the product name).

**Adaptive path (issue #109)**
37. **Learner profile rule** (S3): Shipper needs real users, Git used by hand, and an AI editor or terminal agent; anyone else who has shipped a prototype or more is a Builder; everyone else is a Starter. Page 4 (what to build) never changes placement.
38. **Tool family:** editor and terminal if the learner picked an AI editor or a terminal agent (even with other tools), else app builder.
39. **Quick check items:** 5 random static items from the unit's checkpoint, a fresh draw each attempt, 4 of 5 to skip. No XP, no {Sparks}, no daily goal or streak credit.
40. **Struggling rule:** 3 or more wrong graded answers in one lesson (lesson or replay mode) suggest the first prerequisite not completed by playing it; at most once per unit.
41. **Redo setup** skips the daily goal page and never locks a unit that has progress.

**Backend gaps this doc assumes** (add to `13-backend-api.md`)
- `GET /daily-bug` and `POST /daily-bug/result` should return the bug `number`.
- `/me` returns streak freezes count, next monthly grant date, and `liveAI` availability.

**Components not in `11-design.md`** (add if confirmed): `AIBadge`, `ExerciseScaffold`, `SkeletonCodeLines`, `FallbackNote`, `SparkCost`, `CodeKeyboard`, `OfflineBanner`, `ErrorStateView`, `CelebrationBurst`.
