# Brand

## Name

**Working name: Override.** Everything must be built so the name can change with a one-line edit.

- App Store name: `Override: Code with AI` (22 characters, decided 2026-12-03).
- Subtitle (draft): `Catch the AI's bugs. Daily.` (keep under 30 characters, keyword-rich).

### Why Override
- To override is to take control back: you read what the AI wrote, decide if it's right, and change it when it isn't.
- It names the core skill the app teaches: never accept AI output on trust.

### Known considerations
- "Override" is a common word. Search the App Store, trademarks, and domains before any paid commitment.
- Reserve the name in App Store Connect early.

## Keeping the name changeable (required)

| Thing | Rule |
|---|---|
| Bundle ID | Neutral, permanent. Use `one.nullstack.learn` (or similar). Never include the product name. |
| App Store Connect SKU | Neutral, permanent. |
| Xcode project, targets, modules | Neutral names: `LearnApp`, `LearnWidgets`, `DesignSystem`, etc. |
| Display name (`CFBundleDisplayName`) | From build settings, one place. |
| In-app brand words | All from a single `Brand` enum (see below). Never hardcode in views or strings. |
| Domains, trademarks | Hold off on paid commitments until the name is final. Free: reserve App Store name, social handles. |

### Brand constants (iOS)

```swift
enum Brand {
    static let appName = "Override"
    static let currencyName = "Sparks"
    static let currencyNameSingular = "Spark"
    static let tagline = "Get better answers from AI"
    static let dailyPuzzleName = "Daily Catch"
}
```

Localized strings reference these through interpolation, for example `"Welcome to %@"` with `Brand.appName`. Renaming = edit `Brand` + App Store metadata + icon.

## The AI's voice (no mascot)

**There is no mascot.** The AI is simply "the AI". When the AI writes code, it is labeled as AI-written. When it explains something, it explains it in the app's voice.

### Two modes

The AI appears as a small "AI" badge with an "AI wrote this" label next to the code it wrote. No avatar.

1. **Teacher mode** (lessons, explanations, hints): calm, clear, encouraging, precise.
2. **Confident mode** (bug exercises, code reviews, prompt duels): sure of itself, writes code fast and sometimes wrong. Good-natured when caught.

The modes make it clear when the AI is teaching (trust it) versus being tested (check it). Visually: a small "AI" badge and a subtle style difference between the two modes. Exact treatment TBD.

### Personality
- Confident, witty, never mean.
- Owns mistakes with humor: "Ok fine. That was a bug."
- Celebrates the learner when they win.
- Never condescending about not knowing things.
- Not childish. Audience is teens and adults.

## Voice and copy

### Principles
- Short. Max 2 to 3 short sentences before an interaction.
- Plain English. Define jargon the first time (tap-to-define glossary).
- Direct and friendly, light humor, no forced jokes.
- **No em dashes.** Use commas, colons, periods, parentheses.
- No emoji in core lesson text. Light emoji allowed in celebrations and notifications.

### Sample copy

| Moment | Copy |
|---|---|
| Correct answer | "Nice. You caught it." |
| Wrong answer | "Not quite. Look at line 3 again." |
| AI's buggy code intro | "Trust me, this works." |
| AI caught | "Ok fine. That was a bug." |
| Streak at risk (notification) | "Your streak misses you." |
| Daily Catch share | "I made today's catch in 14s. Can you?" |
| Out of Sparks | "The AI is out of energy for today. Get more Sparks or come back tomorrow." |
| Paywall headline | "Learn to build with AI. And actually understand it." |

## Visual identity (summary, details in 11-design.md)
- One accent color plus neutrals. Accent TBD. A warm `celebration` color is reserved for the streak flame and celebrations.
- SF Pro for UI, SF Mono for code.
- App icon: simple, recognizable at small sizes, no text. Concept TBD (open question).
