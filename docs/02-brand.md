# Brand

## Name

**Working name: Override.** Everything must be built so the name can change with a one-line edit.

- App Store name: `Override: Build with AI` (23 characters, since the 2026-12-21 refocus, replaces `Override: Get Better at AI`).
- Subtitle: `System design and AI coding` (27 characters, since 2026-12-21).
- The working name stays until the name check (issue #10). Only the part before the colon is the brand.

### Why Override
- To override is to take control back: you tell the AI what you want, decide if its answer is right, and change it when it isn't.
- It names the core skill the app teaches: direct AI to build good software, and never accept its work on trust.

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
    static let tagline = "Build real software with AI"
    static let dailyPuzzleName = "Daily Catch"
}
```

Localized strings reference these through interpolation, for example `"Welcome to %@"` with `Brand.appName`. Renaming = edit `Brand` + App Store metadata + icon.

`Brand.tagline` changed on 2026-12-21 for the refocus on software engineering. `dailyPuzzleName` is new: the daily puzzle's name appears in copy, share cards, the widget, and notifications, so it lives in `Brand` too. Internal ids (`daily_bugs` table, `DailyBug` feature folder) stay neutral and are not renamed for copy changes.

## The AI's voice (no mascot)

**There is no mascot.** The AI is simply "the AI". Anything the AI produced in an exercise (an answer, a summary, a draft, code) is labeled as AI output. When the app itself explains something, it uses the app's voice, not the AI's.

### The AI badge

A small "AI" badge sits next to every piece of AI output. No avatar.

| Output | Label |
|---|---|
| Text answers (summaries, emails, facts, plans) | "AI said this" |
| Code (AI for Coding track) | "AI wrote this" |
| A real recorded or live output shown after an answer | "What the AI actually said" |

### Two modes

1. **Teacher mode** (teach cards, explanations, hints): calm, clear, encouraging, precise. This is the app talking, so it has no badge.
2. **Confident mode** (Spot the Hallucination, Predict What the AI Will Say, Prompt Duel, Code Review): sure of itself, fluent, and sometimes wrong. It answers prompts literally and never admits doubt until it is caught. Good-natured when caught.

The modes make it clear when the app is teaching (trust it) versus when the AI is being tested (check it). Visually: confident mode carries the AI badge and, for longer output, a dashed outline; teacher mode has neither (see `11-design.md`, "AI badge and the two modes").

**Recorded and live outputs are real.** The AI's confident mode is a voice for intros and reactions ("Trust me, it's all in there."). The answers learners judge are real model outputs from recorded runs or live calls, lightly trimmed, never invented to sound like a model (see `05-exercise-types.md`).

### Personality
- Confident, fluent, never mean.
- Owns mistakes with humor: "Ok fine. I made that up."
- Celebrates the learner when they win.
- Never condescending about not knowing things.
- Not childish. Audience is teens and adults.
- Tool-neutral: the AI is never presented as ChatGPT, Claude, Gemini, or any other product.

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
| Wrong answer | "Not quite. Check the second sentence against the article." |
| AI's confident intro (Spot the Hallucination) | "Here's your summary. Trust me, it's all in there." |
| AI caught | "Ok fine. I made that up." |
| After Pick the Better Prompt | "Here's what each prompt actually got." |
| Streak at risk (notification) | "Your streak misses you." |
| Daily Catch share | "I caught today's AI mistake in 14s. Can you?" |
| Out of Sparks | "The AI is out of energy for today. Get more Sparks or come back tomorrow." |
| Paywall headline | "Build real software with AI. Know why it works." |

## Visual identity (summary, details in 11-design.md)
- One accent color (cobalt) plus neutrals. A warm amber `celebration` color is reserved for the streak flame and celebrations.
- SF Pro for UI, SF Mono for code.
- App icon: "the open loop", a white ring open at the top right with an amber dot in the gap, on cobalt. No text.
- AI badge: an ink "AI" chip. Teacher mode has no badge; confident mode has the badge and, for longer output, a dashed outline.
