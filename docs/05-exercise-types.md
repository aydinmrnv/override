# Exercise types

Every exercise is one screen, one task. Exercise data is structured JSON (schemas in `12-data-models.md`). **The app checks answers itself** using the data, except where AI grading is explicitly allowed.

## Summary

| Type | Source | Live AI? | Spark cost | Grading |
|---|---|---|---|---|
| Predict the Output | authored / generated pool | No | 0 | Exact match (verified by execution) |
| Tap the Line | authored / pool | No | 0 | Line index match |
| Fill the Blank | authored / pool | No | 0 | Token match (accepted variants listed) |
| Sort It | authored / pool | No | 0 | Every item in its correct group |
| Pick the File | authored / pool | No | 0 | Exact set of correct files |
| Order the Steps | authored | No | 0 | Sequence match |
| Multiple Choice | authored | No | 0 | Option match |
| Pick the Better Prompt | authored / pool | No | 0 | Option match |
| Spot the Bug | generated pool | No (fallback live) | 1 if from AI fallback, 0 from pool for free users within daily allowance (see Sparks) | Verified bug line + diagnosis + fix |
| Code Review | generated pool | No (fallback live) | Same as above | Verdict + problem line |
| Hand Fix (Later) | pool | No | 0 | Normalized code match OR test execution |
| Prompt Duel | live | Yes | 1 | Learner self-judges + AI prompt score (advisory) |
| Build Challenge | live | Yes | 3 | Automated tests in WKWebView (deterministic) |
| Teach It Back | live | Yes | 1 | AI against a fixed rubric (allowed) |
| Code X-ray (launch, see open question 23) | authored | No | 0 | Not graded (interactive) |
| Teach Card | authored | No | 0 | Not graded (read, then Continue) |
| Spot the Bug: Explain | live | Yes | 1 | AI against the bug's stored explanation (allowed) |

Every live type ships with a pre-generated fallback (see `06-ai-system.md`). Checkpoints never use live AI.

> Note on Sparks for pool exercises: pool exercises cost the business almost nothing, but they are the "AI-powered" experience. Free users get a daily allowance of AI exercises (pool or live). Paid users get a large monthly allowance. See `08-monetization.md` and `06-ai-system.md`.

## Types by step of the unit rhythm

Every unit follows the 4-step rhythm in `04-curriculum.md` (decided 2026-12-04, "Concept-first adaptive path"). This is where each type fits. A lesson can mix steps.

| Step | Types |
|---|---|
| 1. Learn the idea | Teach Card, Sort It, Pick the File, Order the Steps (for example "trace the request"), Multiple Choice (for example "diagnose the symptom"), and Predict the Output, Tap the Line, Fill the Blank, or Code X-ray where reading a few lines of code helps |
| 2. Direct the AI | Pick the Better Prompt, Prompt Duel |
| 3. Check the AI | Spot the Bug (Find, Diagnose), Code Review |
| 4. Fix it with the AI | Spot the Bug Fix mode (pick the right fix or follow-up prompt), Pick the Better Prompt for the follow-up request |

`04-curriculum.md` does not place Build Challenge, Teach It Back, or Spot the Bug Explain in a rhythm step. Build Challenge is used in the boss level (see "Boss level" below). Where the other two go is open question 32 in `00-decisions.md`.

Step 4 used to be "fix it by hand". Typing code (Hand Fix and the code keyboard) moved to Later on 2026-12-04, so every fix at launch is picked from options.

**No new types for these concept patterns:**
- **Trace the request** uses **Order the Steps**: put the journey of one tap in order (button, `fetch`, route, query, response, screen update). Plain-language steps, not code lines.
- **Diagnose the symptom** uses **Multiple Choice**: a symptom ("the list shows up empty after you sign in", optionally with an error message or a log line as a `CodeBlock`) and 3 to 4 likely causes. The options are causes, not fixes.

## Teach Card

Teach cards are woven into lessons: one appears right before each new idea, anywhere in a lesson.
- 2 to 3 short sentences plus an optional tiny code example (max 6 lines) and an optional glossary term.
- One primary action: Continue. No grading, no hearts, no XP.
- Can be reopened from the result banner of the exercises that follow it ("Review the idea").

## Static types

### Predict the Output
- Shows a short code snippet (max ~12 lines, phone-width lines).
- Learner picks the output from 3 to 4 options (or types it for short outputs, later levels).
- Distractors are the common misconceptions (for example `"22"` vs `4` for `"2" + 2`).
- **Every correct answer is produced by actually running the code in the pipeline.**

### Tap the Line
- "Tap the line that makes the counter start at 1."
- Code lines are tappable rows. Selection is clear, then Check.

### Fill the Blank
- Code with one or more blanks. Learner taps tokens from a word bank.
- Accepted answers list all valid variants.

### Order the Steps
- Drag (or tap in order) code lines or plain-language steps into the right order.
- Use for algorithms, request/response flows, git workflows.
- **Trace the request** is an Order the Steps item: the steps a request takes from a tap to the database and back.

### Multiple Choice (concept check)
- Plain-language question about a concept. Use sparingly.
- **Diagnose the symptom** is a Multiple Choice item: given what the learner sees, pick the most likely cause.

### Sort It ("Where does this live?")
- **Purpose:** learn which part of an app something belongs to. The core concept-first move: the learner sorts the pieces the AI builds into the right place (frontend, backend, database; committed or ignored; client or server; dev, preview, or production).
- **Layout:** prompt ("Where does each piece live?"), a tray of unplaced item chips (shuffled by the app), and 2 to 4 labeled group boxes below. At default text size the groups sit side by side when 2 fit, otherwise stacked; at large Dynamic Type sizes they always stack. Items are short plain text (max 40 characters), for example "Password check", "Sign up button", "Saved orders".
- **Interaction:** tap an item to select it, then tap a group to place it. Dragging an item onto a group also works, but is never required. Tapping a placed item sends it back to the tray. Check is enabled when the tray is empty.
- **Grading:** correct only when every item is in its correct group. Each item has exactly one correct group. **No partial credit:** one misplaced item makes the answer wrong (1 heart, normal XP rules). The result marks each item: a check for correct, and for each misplaced item the group it belongs in ("Belongs in Backend").
- **Sizes:** 2 to 4 groups, 4 to 8 items, every group has at least one item.
- **Accessibility:** tap-to-place is the VoiceOver path. Each item is a button: "Password check, not placed" or "Password check, in Backend". Each item also has accessibility actions "Move to Frontend", "Move to Backend", and so on, so no drag is needed. Each group reads its label and count ("Backend, 2 items"). Under Reduce Motion, items move without the fly animation. Touch targets are at least 44pt.
- **Verification (pipeline):** no live AI and no code to run, so verification is structural plus owner review (like Multiple Choice). The payload must pass the schema; group labels are unique and non-empty; item texts are unique, non-empty, and at most 40 characters; every item's `group` is a valid group index; every group has at least one item; the explanation is present. Every item is owner-reviewed before it ships (`00-decisions.md`, "Content review"), and the review checks that each item has only one defensible group.

### Pick the File
- **Purpose:** know where a change belongs in a project, so the learner can point the AI at the right file and read its diff.
- **Layout:** a goal card ("Change the color of the Sign up button."), then a small project tree: folders and files from the item's paths, indented, every folder expanded. Folders are labels; only files can be tapped. Max 15 files, max 4 folder levels.
- **Interaction:** tap a file to select it (tap again to clear). When more than one file is correct, the prompt says how many ("Tap the 2 files this change needs."), multi-select is on, and Check is enabled once that many files are selected. With one correct file it is single-select.
- **Grading:** correct only when the selected files are exactly the correct files. The result marks the correct files (success) and any wrong pick (error).
- **Sizes:** 1 to 3 correct files, at least 2 wrong files.
- **Tool family:** the project tree can differ by tool family (app builder vs editor and terminal, `04-curriculum.md`) as separate items with the same goal. How a lesson picks the variant is open question 31.
- **Accessibility:** each file is a button that reads its name and folder ("SignupButton.jsx, file, in src, components"), with the Selected trait when picked. Folders read as headers ("src folder"). The tree is a list, so VoiceOver reads it in order. File names use the monospaced font and wrap instead of truncating at large text sizes.
- **Verification (pipeline):** structural plus owner review. Paths are relative (no leading `/`, no `..`, no empty segments), unique, at most 15, at most 4 folders deep, and each path segment fits on a phone row (max 32 characters). `answerFiles` holds 1 to 3 unique, valid indices, and at least 2 files are not answers. The explanation names why the change belongs there. Owner review checks that the tree looks like a real project of that kind and that no other file in the tree would also be a correct place for the change.

### Pick the Better Prompt
- Two or three prompts for the same goal. Learner picks the one that would get the right result.
- Explanation highlights what made it better (constraints, examples, context).

## AI-powered types

### Spot the Bug
The AI (confident mode) presents code with "Trust me, this works."

**Answer modes (difficulty ramps):**
1. **Find:** tap the broken line.
2. **Diagnose:** choose what's wrong from options ("missing await", "exposed API key", "off by one").
3. **Fix:** choose the correct fix or follow-up prompt. (Hand-typing the fix with the code keyboard is Later.)
4. **Explain:** one sentence why it breaks. AI grades against the stored explanation (Teach It Back rubric).

**Twists:**
- **No bug:** about 1 in 5 exercises has no bug. Learner must tap "Looks correct."
- **Two bugs:** harder levels.
- **"Trust me" pushback:** The AI argues it's fine. Learner must disagree.
- **Timed:** Daily Bug and duels.

**Bug taxonomy** (each bug is tagged so it maps to curriculum):
- `hallucinated-api`: method/function that doesn't exist
- `off-by-one`, `wrong-condition`, `missing-edge-case` (empty, null, zero)
- `missing-await`, `unhandled-promise`
- `type-coercion` (`"2" + 2`)
- `exposed-secret`, `unvalidated-input`, `injection`
- `a11y-missing-label`, `a11y-missing-alt`
- `mutation-bug`, `scope-bug`
- `overcomplicated` (not a bug: a quality issue, used in Code Review)

### Code Review
The AI submits a "pull request": title, description (what it claims), code.

- Learner picks verdict: **Approve**, **Bug**, **Security issue**, **Overcomplicated**.
- If not approve, tap the problem line.
- About 1 in 4 PRs are genuinely fine.
- Feedback explains, and the AI reacts in its own voice.

### Hand Fix (Later)
- Cut from launch on 2026-12-04 with the code keyboard (see `00-decisions.md`, "Concept-first adaptive path"). Kept here for when it returns.
- Shows broken code with the bug highlighted (or not, at higher levels).
- Learner edits the line using the **code keyboard**: standard keys plus a symbols row `{ } ( ) [ ] ; = " ' < > + - . ,` and autocomplete chips for identifiers in scope.
- Graded by: normalized match against accepted fixes (whitespace/quote-insensitive) OR running the provided tests against the edited code in a JavaScriptCore sandbox on-device (no network, timeout).

### Prompt Duel (live)
1. Goal card: "Make a button that counts clicks and resets at 10."
2. Learner writes a prompt (max 400 chars) or assembles one from chips (easier levels).
3. Backend sends it to the "very literal junior developer" prompt. Response: code, assumptions made, a question to check intent, prompt score 1 to 5, better prompt.
4. App shows code and assumptions. Learner answers "Does this do what you wanted?"
5. Reveal: prompt score and better prompt. XP scales with score.

Self-judging is fine here: the lesson is noticing the gap between what you asked and what you meant.

### Build Challenge (live)
1. Challenge: "Build a signup form that rejects invalid emails and shows an error message."
2. Learner writes a prompt. The AI generates a single-file HTML page (HTML + CSS + JS inline, no external network).
3. Page renders in a sandboxed `WKWebView` (JavaScript enabled, no network, no navigation).
4. The app injects the challenge's **hidden test script** and runs it:
   - Functional checks (DOM queries, simulated events, assertions)
   - Accessibility checks (axe-core bundled in-app, subset of rules)
   - Basic quality checks (no inline secrets, no `eval`)
5. Results: each requirement pass/fail, total score, attempts used. Learner can refine the prompt (each attempt costs Sparks).
6. Optional: AI rubric for "layout is reasonable" only, clearly labeled as advisory.

Challenge definitions (requirements + test script) are authored and verified in the pipeline against a known-good reference solution and known-bad solutions.

### Teach It Back (live)
- "Explain in one or two sentences why this loop never stops."
- AI compares the answer to a stored reference explanation and rubric (key ideas that must appear, misconceptions to flag).
- Returns: pass/partial/fail, the key idea missed, one-sentence correction.
- Allowed to be AI-graded because the rubric is fixed and stored.

### Confused Client (Later)
- The AI plays someone with a vague app idea. Learner picks (or writes) clarifying questions. Ends by choosing the best spec.

## Boss level (paid, free preview)
- One per unit, after the checkpoint. A multi-step mini project (3 to 5 steps) where the learner guides the AI and checks each piece.
- Web units use Build Challenge steps that build on each other. Other units chain verifiable steps (Code Review, Order the Steps, Predict the Output, Multiple Choice) around one mini project.
- Free users can play step 1 as a preview. Steps 2 onward need a paid plan.
- Outlined per unit in `18-lesson-plan.md`.

## Code X-ray (interactive, not graded)
- Step through code with a scrubber. Variables panel shows values changing. Current line highlighted.
- Execution traces are pre-computed in the pipeline (instrumented run), so the app just plays them back.

## Feedback rules (all types)
- Correct: short positive line, haptic, XP animation. Show explanation only if useful.
- Wrong: calm state, highlight the relevant line, short explanation, lose a heart (free users). Never shame.
- Every explanation is max 2 short sentences, with a "Learn more" link to the source when relevant.
