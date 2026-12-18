# iOS app

> Updated 2026-12-17 for the pivot to teaching AI prompting and use. The daily puzzle is the Daily Catch in copy (`Brand.dailyPuzzleName`); internal names such as `DailyBug` stay. The full screen spec is `19-screens.md`; where this summary and that doc differ, `19-screens.md` wins.

## Targets

| Target | Purpose |
|---|---|
| `LearnApp` | Main app |
| `LearnWidgets` | Widget extension (Daily Catch, streak) + Live Activities |
| `LearnKit` (Swift package, local) | Shared models, design system, brand, content decoding, grading logic (used by app and widgets) |
| `LearnAppTests` | Swift Testing |

Bundle ID: `one.nullstack.learn` (neutral, permanent). Display name from build settings (`Override`).

## Folder structure

```
ios/
├── LearnApp/
│   ├── App/                    # App entry, root navigation, environment setup
│   ├── Features/
│   │   ├── Onboarding/
│   │   ├── Home/               # Learning path
│   │   ├── Lesson/             # Lesson runner + exercise views
│   │   │   ├── Exercises/      # One view per exercise type
│   │   │   └── CodeView/       # CodeBlock for the AI for Coding unit, until it moves to the design system
│   │   ├── DailyBug/           # Daily Catch (internal name kept)
│   │   ├── BossLevel/          # Multi-step boss levels
│   │   ├── Sparks/             # Balance, daily claim, Spark store
│   │   ├── Paywall/
│   │   ├── Profile/            # Streak, XP, stats, settings
│   │   ├── Settings/           # Reminder, haptics, privacy, account deletion
│   │   ├── Leagues/            # V1.1
│   │   └── Glossary/
│   ├── Services/
│   │   ├── APIClient.swift     # actor, typed endpoints
│   │   ├── AuthService.swift   # Sign in with Apple + Supabase session
│   │   ├── ContentStore.swift  # pack download, cache, lookup
│   │   ├── ProgressStore.swift # SwiftData record; ProgressSyncQueue.swift uploads it
│   │   ├── PurchaseService.swift # RevenueCat (purchases, CustomerInfo, entitlements)
│   │   ├── SparkService.swift
│   │   ├── OnDeviceAI.swift    # Foundation Models wrapper (availability-gated)
│   │   ├── Analytics.swift     # PostHog wrapper, anonymous id, opt-out
│   │   ├── Haptics.swift
│   │   └── Notifications.swift
│   └── Resources/              # Localizable.xcstrings, assets, bundled starter pack
├── LearnKit/
│   ├── Brand/                  # Brand constants
│   ├── DesignSystem/           # Colors, typography, spacing, components (TextBlock, ChatBubble, SlotCard, ...)
│   ├── Models/                 # Codable models mirroring 12-data-models.md
│   └── Grading/                # Pure grading functions (heavily tested)
└── LearnWidgets/
```

Later (not built for launch): `CodeXray/` (execution trace player) and `BuildChallenge/` (WKWebView host and test runner). See the Later section below.

## Navigation

Tab bar (3 tabs, keep it minimal):
1. **Learn:** the path (home)
2. **Daily:** the Daily Catch, leagues (V1.1), friends (V1.1)
3. **Profile:** streak calendar, XP, stats, Sparks, settings, subscription

Lessons and paywalls present full screen (`fullScreenCover`). Glossary and explanations as sheets with detents.

## Key screens

The full screen-by-screen spec (layout, states, copy, events, accessibility) is `19-screens.md`. This section is the summary.

### Onboarding (goal: catch a real AI mistake within 60 seconds)
1. Welcome: one line ("The AI answers. You catch what it made up."), with `Brand.tagline` under it.
2. **Immediately** a first Spot the Hallucination (Find mode, very easy, no hearts). Win it.
3. Quick questions: how often you use AI (every day / a few times a week / now and then / hardly ever), what you use it for most (work / school / writing / coding / everyday stuff), daily goal (1, 2, or 3 lessons). The first two change example wording only, never the path (no placement at launch).
4. Notification permission (with a clear reason: streak reminders, the Daily Catch).
5. Sign in with Apple (skippable: continue as guest).
6. Paywall with trial (skippable, "Continue for free" clearly visible).
7. Land on the path with the first lesson highlighted.

### Learning path (home)
- Vertical path of lesson nodes grouped by unit headers. Current node prominent. Completed nodes checked.
- Top bar: streak count, Sparks, hearts (free).
- Track switcher at top.

### Lesson runner
- Progress bar at top, close button, hearts.
- One exercise per screen. Primary button at bottom: Check → Continue.
- Result banner slides up from the bottom (correct/incorrect), with short explanation and "Explain differently" (on-device AI or alternate text).
- End of lesson: XP earned, accuracy, streak extended animation, AI reaction line.

### Exercise views (one per type)
Each conforms to a protocol:

```swift
protocol ExerciseView: View {
    associatedtype Item: ExerciseItem
    init(item: Item, onAnswer: @escaping (AnswerResult) -> Void)
}
```

Grading is pure and lives in `LearnKit/Grading` (`func grade(_ item: SpotHallucination, answer: SpotHallucinationAnswer) -> AnswerResult`). Views never decide correctness themselves. Only tier A (fixed key) items can cost a heart. Prompt Duel requirement checks (tier B) also live in `LearnKit/Grading`, so the app re-runs them on a cached answer offline with the same result as the backend.

### TextBlock (most important component)
- Renders prompts, AI answers, sources, and chat turns as plain text in the system font (Dynamic Type), split into spans (sentences or phrases) by the content, never by the app.
- Modes: read-only, tappable spans (single/multi select), highlight span(s) with reason, inline blank slots, numbered source sentences.
- Same API as `CodeBlock`, so Tap the Part works on both.
- Fully accessible: each span is an accessibility element, read in order, with its selected or highlighted state.

### CodeBlock (AI for Coding unit)
- Renders `[String]` lines in SF Mono with syntax highlighting (lightweight tokenizer for JS/HTML/CSS; no web view).
- Modes: read-only, tappable lines (single/multi select), highlight line(s) with reason, inline blank slots. No editable lines at launch.
- Line numbers, phone-width design (content authored to fit; horizontal scroll as a fallback only).
- Fully accessible: each line is an accessibility element ("Line 3: total equals total plus item dot price"), with symbol names spoken clearly.

### Build the Prompt and Prompt Duel input
- Build the Prompt: `SlotCard`s (Goal, Audience, Context, Constraints, Format), each filled with one `TokenChip` from a bank. After Check, a `RecordedOutputCard` shows a real recorded output for the chosen chips.
- Prompt Duel: easier levels reuse the slot layout; harder levels use a `TextEditor` capped at 400 characters. The answer shows in a `ChatBubble` with `AIBadge`, then one row per requirement check (pass or fail, icon and text).

### Later: code keyboard and Build Challenge
Moved out of launch on 2026-12-17 with Hand Fix and Build Challenge (`19-screens.md` Later appendix). When they return:
- Code keyboard: custom input view above the system keyboard with a symbol row and identifier chips, for Hand Fix and short typing exercises.
- Build Challenge: prompt input, generated page in a `WKWebView` preview plus a code tab, "Run checks", requirement checklist. WKWebView config: `WKWebpagePreferences.allowsContentJavaScript = true`, no network (block via `WKContentRuleList` all URLs except `about:`), no navigation (`decidePolicyFor` cancels), non-persistent data store. Test script and axe-core bundled in the app, injected with `WKUserScript`; results returned via `WKScriptMessageHandler` as JSON.

### Paywall
- See `08-monetization.md` for rules. A RevenueCat Paywall (`RevenueCatUI.PaywallView`) configured in the RevenueCat dashboard, wrapped in our own `PaywallScreen` for triggers, the founding spots strip, and analytics. The Spark store stays custom SwiftUI.

## Platform features

- **Widgets (WidgetKit):** small (streak), medium (Daily Catch teaser + streak). Timeline refresh daily + on lesson completion via `WidgetCenter.reloadAllTimelines()`. Shared data via App Group.
- **Live Activities (V1.1):** streak-at-risk in the evening, Daily Catch timer.
- **Foundation Models:** `OnDeviceAI` service checks availability; used for "Explain differently" and hints. Fallback to authored alternate text.
- **Haptics:** `.sensoryFeedback` modifiers (success, error, impact) routed through settings toggle.
- **Notifications:** local notifications for streak reminders and trial ending; remote push optional later.
- **RevenueCat:** `Purchases.configure` at launch with the Supabase user id, `customerInfoStream` drives the `pro` entitlement in the app, offerings prefetched for the paywall.

## Persistence

SwiftData models (local):
- `LocalProgress` (lesson/exercise completion, XP events)
- `SeenItem` (pool item ids seen)
- `SyncQueueItem` (pending uploads). Built in issue #31 as `ProgressSyncQueue` (Services/Progress), a JSON queue in the shared `UserDefaults` until SwiftData lands (see `docs/decisions/open/2026-12-17-progress-sync-rules.md`)
- `CachedPack` metadata (version, checksum, path)

Server is the source of truth for Sparks, purchases, streak (with local optimistic updates). Conflict rule: union of completions, max of XP, server wins for Sparks.

## Accessibility checklist
- Dynamic Type through XXL (layout reflows, text blocks reflow; code blocks support a larger mono size with horizontal scroll).
- VoiceOver: every control labeled, text spans and code lines readable, AI output announced with its badge, result announcements (`AccessibilityNotification.Announcement`).
- Reduce Motion: replace celebrations with fades.
- Color is never the only signal (icons + text for correct/incorrect).
- 44pt minimum touch targets.

## Testing
- Grading logic: exhaustive Swift Testing tests per exercise type.
- Content decoding: decode every JSON fixture from `content/` and a sample pack.
- Spark/streak math: unit tests including time zone and day boundary cases.
- UI: previews for every screen in light/dark and large Dynamic Type.
