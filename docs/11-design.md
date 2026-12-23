# Design

## Direction: "Linear meets Duolingo"

Duolingo's addictive loop and warmth, with a clean, grown-up, professional look. The audience is teens and adults who use AI for school, work, and life. The app should feel like a pro tool that happens to be fun. **An app that teaches people to judge AI output loses credibility instantly if it looks cheap.**

## Principles

1. **One thing per screen.** One question, one primary action.
2. **The exercise is the hero.** On exercise screens, the prompt, the AI output, or the code being judged gets the most space and the best typography.
3. **Instant.** Pre-generated content loads with no spinners. Live AI shows progress (code streaming in or skeleton lines), never a blank wait.
4. **Motion with meaning.** Animate to explain (variables changing, a bug line highlighting, XP flowing to the counter), not to decorate.
5. **Restraint.** One accent color, plenty of space, few badges, no popups stacked on popups.
6. **Native.** Use current Apple design language and system components. It should feel like it belongs on iOS.

## Color

Final palette (issue #52, 2026-12-17). Values live in `ios/LearnKit/DesignSystem/Resources/Colors.xcassets` and views use them only through `LearnColor` tokens.

| Token | Light | Dark | Use |
|---|---|---|---|
| `background` | `#F7F7F5` | `#0E0F11` | Screen background |
| `surface` | `#FFFFFF` | `#17181B` | Cards |
| `surfaceElevated` | `#FFFFFF` | `#202227` | Sheets, banners |
| `border` | `#E2E3E6` | `#2C2E33` | Hairlines on cards and secondary buttons |
| `textPrimary` | `#111214` | `#F2F2F3` | Body text, AI badge fill |
| `textSecondary` | `#50535A` | `#A9ACB3` | Supporting text |
| `textTertiary` | `#62666D` | `#8E929A` | Line numbers, captions, AI card outline |
| `accent` ("cobalt") | `#2B4BDB` | `#7F9BFF` | Primary buttons, current path node, links. One accent only. |
| `textOnAccent` | `#FFFFFF` | `#0E0F11` | Text and icons on `accent` |
| `choice` | `#EAEDF6` | `#262932` | Anything the learner can pick: answers, items to pack, slots, chips (`.choiceSurface()`). No outline until it is graded |
| `hero` | `#2B4BDB` | `#2340B8` | The blue header of Learn |
| `textOnHero` | `#FFFFFF` | `#FFFFFF` | Text on `hero`, and the fill of the button on it |
| `heroMark` | `#FFB020` | `#FFB020` | The dot in the ring and the flame on `hero`. Never text |
| `celebration` ("amber") | `#C76A00` | `#FFB020` | Streak flame and celebrations. Not for UI controls. |
| `stage` | `#151821` | `#151821` | The dark area pictures are drawn on. The same in both modes. Also the text on `stageMark` |
| `stagePanel` | `#232838` | `#232838` | A box or card on the stage. No outline, except the dashed one of AI output |
| `stageLine` | `#434A5E` | `#434A5E` | Its outline. Decoration only |
| `stageMark` | `#FFB020` | `#FFB020` | On the stage only: the one thing that moves or matters. A fill or a line, never text |
| `success` | `#1E7A3A` | `#4ADE80` | Feedback, with icon and text |
| `error` | `#C62828` | `#FF7A7A` | Feedback, with icon and text |
| `warning` | `#9A5800` | `#FBBF24` | Feedback, with icon and text |
| `codeBackground` | `#F0F1F3` | `#1B1D21` | Code blocks (slightly differs from surfaces so code reads as code) |
| `codeKeyword`, `codeString`, `codeNumber`, `codeComment`, `codeFunction`, `codePunctuation` | see asset catalog | see asset catalog | Code theme |

Why cobalt: it reads as calm and trustworthy (the app is the teacher you can trust), it stays clear of the purple gradients most AI apps use, and it pairs with amber for the one warm brand moment (streak, celebrations, the dot in the icon).

Contrast rules, checked in CI by `.github/scripts/check-contrast.mjs` (light and dark):

- 4.5:1 for every text token, `accent`, and feedback colors on `background`, `surface`, `surfaceElevated`, and `codeBackground`.
- 4.5:1 for `textOnAccent` on `accent` and for every syntax color on `codeBackground`.
- 3:1 for `celebration` (a graphic, never text) on the three surfaces.

Changing a color value means the check must still pass. Adding a token that carries text means adding it to the check.

- **Dark mode is first-class**, designed together with light mode, not inverted later.
- Feedback colors are always paired with an icon and text, never color alone.

## Typography

- **UI:** SF Pro (system). Use text styles (`.title`, `.headline`, `.body`, `.footnote`) so Dynamic Type works.
- **Display** (`LearnFont.display`): SF Pro bold in its wide style, for the one big title of a screen, such as the unit on Learn. One per screen.
- **Code:** SF Mono, scaled with Dynamic Type (relative to `.body`). In `CodeBlock` it stops growing at `accessibility2` (about twice the default size); prompts and answers keep scaling.
- Lesson prompts: `.title3` semibold. Explanations: `.body`. Max 2 to 3 short sentences.

## Spacing and shape

- 8pt grid. Screen padding 20pt. Card padding 16pt.
- Corner radius tokens: small 8, medium 14, large 22. Buttons and cards use continuous corners.
- Touch targets ≥ 44pt.

## Code presentation

- SF Mono, line height ~1.4, line numbers in `textTertiary`.
- Authored for phone width (~38 characters). Horizontal scroll only as fallback, with a fade at each edge that has more code. Teach cards don't scroll sideways: long lines continue below, beside the line number. The block scrolls by itself to the blank being filled, and back to the start when result icons appear.
- **Tappable lines:** full-width row hit area, clear selected state (accent outline + subtle fill), haptic tick on select. Rows keep one height (44pt or more) before, during and after an answer.
- **Highlight states:** bug line (error tint + icon), fixed line (success tint), current execution line in Code X-ray (full-row accent tint).
- AI-written code carries the AI output header (`AIOutputHeader(.code)`: badge plus "AI wrote this").

## Charts and diagrams

- One accent: the marked bar, line, box, or message is `accent`, everything else is `textTertiary` or `border`. No rainbow palettes. Two lines also differ by dash, with a legend.
- Pictures are drawn on the lesson's dark `stage` in both modes, with the dark values of the other tokens (`.stageArea()`). `stageMark` is only for what moves or matters now: messages, the marked row, the outline of the active part. The ring's own arrows are `textSecondary`. Parts with nothing to do in a step lose their fill. A browser window stays a light page, because that is what the visitor sees.
- Values are written next to the bars, so color and length are never the only label.
- One scale per chart, starting at zero. Bars are thin with a rounded end. Shares (`%`, or a unit such as `of 50`) are drawn on a track that stands for the whole, so 45% never fills the width.
- An arrow that skips a row of a diagram runs down the side, never behind a box.
- Where the numbers come from is always shown under the chart.

## The look (2026-12-22)

Aydin picked this direction from pictures, after finding that every element was the same white card and nothing led the eye.

- **One area leads.** Each main screen has one full-width field of color with the thing to do in it. Lists below it sit on the page itself, without a card around each part.
- **A lesson has two areas.** The dark `stage` on top holds the situation, the picture, and everything the AI does. The light area below is the learner's turn. A picked answer turns solid blue, and in Drive the Agent it becomes the learner's message on the stage. The result is a full-width tinted panel.
- **The ring is ours.** The ring with a dot from the app icon marks progress everywhere: `ProgressRing` has one part per lesson and the dot where the learner is. No padlocks.
- **No text the screen already shows** (Aydin, 2026-12-22). No helper lines, hints or subtitles that repeat a symbol, a title or a button. VoiceOver still gets the full words.
- **Size shows importance.** One display title, readable row titles, quiet details.

## Key components (design system)

- `PrimaryButton` (Check / Continue), `SecondaryButton`. Disabled: `surfaceElevated` fill, `border` hairline, `textTertiary` label (never faded with opacity). `Button(role: .destructive)` with the primary style: `error` fill, for actions that can't be undone.
- `.learnText` button style: text-only actions with a real 44pt tap area. `error` text with `Button(role: .destructive)`
- `.learnCard()`: every standard content card (surface, 1pt `border`, `Radius.medium`, 16pt padding). `.cardSurface()` is only its fill and border. On the dark stage both are a plain `stagePanel` without an outline
- `.choiceSurface()`: the fill of everything the learner picks, shared by `OptionCard` and the rows and slots of other exercises
- `CloseButton`: the system X, neutral, in the toolbar of sheets and covers. The lesson header's X has the same color
- `SourceLink`: "Based on {source}", footnote, `accent`, with an arrow. Under a chart it says "Source: {source}"
- `TextBlock` (prompt, AI answer, and source styles; read-only, tappable spans, and highlight modes for Tap the Part and Spot the Hallucination; shares selection rules with `CodeBlock`)
- `CodeBlock` (modes described in `10-ios-app.md`)
- `OptionCard` (multiple choice, diagnosis, verdicts). Shakes once when it turns wrong; other views use `.shake(whenWrong:)`
- `TokenChip` (fill the blank, prompt builder). Used: `textTertiary` text in a dashed outline, in the same place, so the bank never moves
- `ResultBanner` (correct/incorrect sheet from bottom)
- `ProgressRing` (large on Learn, small in unit headers, and the current lesson's mark)
- `PathNodeView` (locked, available, current, complete, checkpoint)
- `StatPill` (streak, Sparks, hearts; white and without a capsule inside `.statPillOnHero()`)
- `ProgressHeader` (on the stage: close, a bar with one part per step, hearts)
- `.stageArea()`: the stage across the whole width. `LightStatusBar` keeps the clock white over it
- `.heroArea()`: the blue field across the whole width. `HeroButtonStyle` is its button: white for the one thing to do, an outline for a second one. `.fieldNavigationBar(_:)` continues a field or the stage up to the top edge
- `RewardHero`: the blue field of lesson complete, the checkpoint result, the streak milestone and the daily puzzle's result, with `RewardRing` (the ring with a symbol in it) as its mark
- `softEdgeBar` (solid bottom button bar of live exercises; content fades out in the last 16pt before it, and never shows behind the controls)

## Motion and feedback

- Correct: quick scale/bounce on the banner, success haptic, XP number ticks up.
- Wrong: gentle shake of the selected option (disabled under Reduce Motion), error haptic, calm banner. No harsh red full-screen flashes.
- Lesson complete: one celebration moment (XP + streak). Keep it under 2 seconds and skippable.
- Spring animations, short durations. Respect Reduce Motion everywhere.

## Sound

Optional, off by default. Subtle UI sounds for correct/wrong/complete.

## Things to avoid

- Badges, banners, and popups everywhere
- Childish illustrations or cartoon overload
- Walls of text
- Gradient washes and generic "AI app" aesthetics
- Emoji in core lesson text
- Fake urgency (except the honest, real founding lifetime limit)

## Screens to design first

1. **Lesson screen** (Spot the Bug: code + tappable lines + Check)
2. **Result state** (correct and incorrect)
3. **Home path**
4. **Paywall**

If these four feel great, every other screen follows their patterns.

## App icon

**Concept: the open loop.** A thick white ring, open at the top right, with an amber dot in the gap. The ring is the loop of asking an AI and taking its answer. The dot is the learner stepping in to check it and take control (the meaning of the name). It also reads as an "O" without being a letter, so it survives a rename.

- Light: white ring and amber dot on cobalt. Dark: cobalt-dark ring and amber dot on the system's dark background. Tinted: grayscale.
- Geometric, no text, no mascot, no gradient. Readable at 20pt (checked at 20, 29, 40, 60, and 120pt).
- Sources: `docs/assets/app-icon/*.svg`. The 1024pt PNGs in `ios/LearnApp/Resources/Assets.xcassets/AppIcon.appiconset` are rendered from them (the light and tinted PNGs have no alpha, as the App Store requires). Edit the SVG first, then re-render.

## AI badge and the two modes

The AI's two modes (`02-brand.md`) look different, so learners always know whether to trust or check.

| Mode | Where | Look |
|---|---|---|
| **Teacher** (the app talking) | Teach cards, explanations, hints, result banners | Plain surfaces and solid outlines. No badge. |
| **Confident** (the AI talking) | AI answers, drafts, code, recorded outputs, the AI's reactions | `AIBadge` next to the output. Longer output sits in `AIOutputCard`: same surface, **dashed** `textTertiary` outline that says "check this". |

- **`AIBadge`:** a small ink chip, "AI" in heavy monospaced caption, `background` text on a `textPrimary` capsule. It never uses the accent, because the accent is the app's color and the AI must never look like the app vouching for it.
- **`AIOutputHeader(kind)`:** badge plus label. `.text` "AI said this", `.code` "AI wrote this", `.actual` "What the AI actually said". VoiceOver reads it as one header ("AI, AI said this").
- Short AI lines (like the reaction on Lesson Complete) use the badge inline with no card.
