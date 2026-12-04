# Lesson plan (launch units)

> **Superseded (2026-12-04).** This outline describes the old 11-unit coding-first plan and is **not current**. The launch plan is the 12-unit concept-first graph in `04-curriculum.md` (decision in `00-decisions.md`, "Concept-first adaptive path"). Issue #110 rewrites this doc for the new graph. Until then, use it only for format (lesson table columns, sequences, prefixes) and for the existing `u01` pack; ignore its unit list, the `fixByHand` step, and the Hand Fix (`hf`) items, which moved to Later.

Lesson-by-lesson outline for the 11 launch units of Override. This is the authoring spec: the pipeline turns each row into lesson JSON and generation specs. Unit list, rhythm, and course sources come from `04-curriculum.md`. Exercise types come from `05-exercise-types.md`. Spark costs come from `00-decisions.md` (planning round 2) and `08-monetization.md`.

## How to read this doc

- One section per unit: a header (goal, prerequisites, languages, sources), a lesson table, a checkpoint row, and a boss level.
- **Step** is the lesson's main place in the 4-step rhythm, and maps to the lesson `step` field in `12-data-models.md`: **H** learn by hand (`learnByHand`), **D** direct the AI (`directAI`), **C** check the AI (`checkAI`), **F** fix by hand (`fixByHand`). Most lessons also touch the other steps briefly.
- **Sequence** is the exercise order inside the lesson. `po×3` means three Predict the Output items in a row. `TC` is a teach card. A language tag like `(Py)` marks items that use a language other than the unit default.
- **Graded** counts every item except `TC` and `xr` (both ungraded). Target: 8 to 12 graded items, at most 15 screens in total, 3 to 8 minutes.
- **Live AI** lists the live exercises in the lesson and the pre-generated fallback served when the learner is out of Sparks or the daily AI cap is hit.
- **Targets** are bug tags from the taxonomy in `05-exercise-types.md`, plus misconceptions in plain words. Tags marked with `*` are proposed new tags (see open questions at the end).
- **basedOn** is the primary source the lesson cites. Full URLs live in the lesson JSON and are link-checked by the pipeline. Lessons cite sources, they never copy them.

### Ids

| Thing | Pattern | Example |
|---|---|---|
| Unit | `u01` to `u11` | `u06` |
| Lesson | `<unit>-l<nn>` | `u06-l03` |
| Checkpoint | `<unit>-cp` | `u06-cp` |
| Boss level | `<unit>-boss` | `u06-boss` |
| Exercise | `<prefix>_<unit>_<nnnn>` | `stb_u03_0012` |

### Type prefixes

| Prefix | Type (`type` field) | Graded | Live AI | Sparks |
|---|---|---|---|---|
| `tc` | Teach card (`teachCard`) | No | No | 0 |
| `po` | Predict the Output (`predictOutput`) | Yes | No | 0 |
| `ttl` | Tap the Line (`tapTheLine`) | Yes | No | 0 |
| `fb` | Fill the Blank (`fillBlank`) | Yes | No | 0 |
| `ord` | Order the Steps (`orderSteps`) | Yes | No | 0 |
| `mc` | Multiple Choice (`multipleChoice`) | Yes | No | 0 |
| `pbp` | Pick the Better Prompt (`pickBetterPrompt`) | Yes | No | 0 |
| `stb` | Spot the Bug (`spotTheBug`), Find / Diagnose / Fix modes | Yes | No | 0 |
| `stb+ex` | Spot the Bug with the live Explain step (same `stb` id, `explain: true` in the lesson ref) | Yes | Yes | 1 |
| `cr` | Code Review (`codeReview`) | Yes | No | 0 |
| `hf` | Hand Fix (`handFix`), code keyboard | Yes | No | 0 |
| `pd` | Prompt Duel (`promptDuel`), id names the goal | Self-judged + advisory score | Yes | 1 |
| `bc` | Build Challenge (`buildChallenge`), id names the challenge definition | Yes (deterministic tests) | Yes | 3 per attempt |
| `tib` | Teach It Back (`teachItBack`) | Yes (fixed rubric) | Yes | 1 |
| `xr` | Code X-ray (`codeXray`), pre-computed trace | No | No | 0 |

### Lesson anatomy

1. **Teach card** right before each new idea: 2 to 3 sentences plus a tiny code example (max ~6 lines). Any output shown on a teach card is produced by running the code, like Predict the Output.
2. **Hand exercises** on that idea (po, ttl, fb, ord, mc, xr).
3. **AI exercises**: the AI wrote this code or this prompt (pbp, stb, cr, pd, bc, tib).
4. **Fix**: end on a fix or explain beat (hf, stb Fix mode, or tib) when the lesson's idea allows it.

A lesson can repeat steps 1 and 2 for a second idea. Lessons unlock in order. Any unit can be skipped by passing its checkpoint.

### Sparks reminder

Prompt Duel 1, Teach It Back 1, Spot the Bug Explain 1, Build Challenge 3 per attempt. Free: 10 Sparks per day. Paid: 1,500 per month. When the learner has no Sparks, or the free daily AI cap is hit, the exercise runs its pre-generated fallback and no Spark is charged. Pool items (stb, cr) cost free users 1 Spark each, as designed in `08-monetization.md` (confirmed 2026-12-03); paid users draw them from the monthly grant. A free learner out of Sparks can skip a pool item (no XP, no heart lost). Checkpoints never use live AI.

### How the pipeline consumes this doc

1. Each unit header becomes `content/units/uNN.json` (concepts, `basedOn`, lesson ids, checkpoint and boss ids).
2. Each lesson row becomes `content/lessons/uNN-lNN.json`. The sequence expands into exercise refs: `TC` and `xr` become static ids, hand types become static ids or pool refs (concept + difficulty), live types become goal or challenge ids with a fallback id.
3. The sequence counts per type feed `content/generation/specs/uNN.json`. Each pool is sized at 3 times the slots that use it (lessons + checkpoint), and never below the per-unit targets in `07-content-pipeline.md`, so replays rarely repeat items.
4. Every item passes verification (`pnpm content verify`) and owner review before it ships. Git items run real `git` in the sandbox. SQL items run in SQLite in the sandbox. Python items run in the Docker sandbox; Python Hand Fix is graded on device by normalized match only (no on-device Python).
5. The **Targets** column becomes the `bugType` list for generated stb and cr items in that lesson.

---

## u01: Code that runs vs code that looks right

- **Goal:** After this unit you can predict what a short program prints before you run it, and you stop trusting AI code just because it looks right.
- **Prerequisites:** none (first unit, the vertical slice).
- **Languages:** JavaScript.
- **Sources:** MDN (JavaScript first steps, variables, data types, operators); CS50P week 0; Willison, "If you haven't seen it run, it's not a working system".
- **AI angle:** the AI sounds sure even when it is wrong. Predict before you trust.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u01-l01 | H | Code runs in order | A program is instructions run top to bottom, one at a time | TC, po×3, xr×1, TC, ord×2, ttl×2, stb×1 | none | order-of-execution: "all lines run at once" | MDN: JavaScript first steps |
| u01-l02 | H | Named boxes | A variable names a value; `let` can change, `const` cannot | TC, po×3, TC, fb×2, ttl×2, stb×1, hf×1 | none | `=` read as "equals"; reassigning a `const` | MDN: Storing information (variables) |
| u01-l03 | H | Text, numbers, true and false | Strings, numbers, and booleans behave differently; `"2" + 2` is `"22"` | TC, po×3, TC, mc×2, po×2, stb×1, hf×1 | none | `type-coercion` | MDN: JavaScript data types |
| u01-l04 | D | Ask the AI | A clear prompt names inputs, outputs, and exact values | po×1, TC, pbp×3, TC, pd×1, pbp×2, mc×1 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | vague prompts; "the AI will guess what I meant" | Anthropic prompt tutorial ch. 2 (be clear and direct) |
| u01-l05 | C | Trust me, it works | Predict the AI's code before believing its claim | TC, stb×3, stb+ex×1, TC, cr×2, po×2 | stb+ex (fallback: pick the reason from 3) | `type-coercion`, `hallucinated-api`, `const` reassignment | MDN: Expressions and operators |
| u01-l06 | F | Fix it yourself | Fix a one-line bug with the code keyboard | TC, hf×4, stb×2, TC, tib×1, po×1 | tib (fallback: pick the best explanation from 4) | `type-coercion`, `const` reassignment | MDN: Number() conversion |

**Checkpoint u01-cp:** 13 items: po×4, ttl×2, fb×2, mc×1, pbp×1, stb×2, cr×1. Pass at 80% (11 of 13). No live AI.

**Boss u01-boss: Tip splitter.** The learner directs the AI to build a one-page tip calculator.
1. `bc`: show the bill total from two number inputs (test types 20 and 5 and expects `25`, not `205`).
2. `bc`: add a tip percent field.
3. `bc`: split by number of people, shown with 2 decimals.
4. `cr`: review the AI's final page (approve or name the problem line).

Verified by hidden test scripts per step (input values in, text out) and a pre-authored `cr` item. Free preview: step 1.

---

## u02: Decisions and edge cases

- **Goal:** After this unit you can read `if`/`else` logic, list the edge cases (empty, null, zero), and catch AI code that forgets them.
- **Prerequisites:** u01.
- **Languages:** JavaScript.
- **Sources:** MDN (`if...else`, comparison operators, truthy, falsy, logical operators); CS50P week 1; GitHub Docs, "Review AI-generated code".
- **AI angle:** the AI forgets empty, null, and zero.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u02-l01 | H | If this, then that | `if`/`else` picks one path based on a condition | TC, po×3, xr×1, TC, ttl×2, fb×2, stb×1 | none | both branches run; `else` needs a condition | MDN: if...else |
| u02-l02 | H | Comparing values | `===`, `<`, `<=`, the logical operators, and why `===` beats `==` | TC, po×3, TC, fb×2, mc×1, TC, po×2, hf×1 | none | `wrong-condition`, `type-coercion` | MDN: Equality comparisons and sameness |
| u02-l03 | H | Truthy, falsy, and empty | `0`, `""`, `null`, `undefined` are falsy; empty arrays are not | TC, po×4, TC, mc×2, ttl×2, stb×1 | none | `missing-edge-case`, `type-coercion` | MDN: Falsy |
| u02-l04 | D | Tell the AI the edge cases | Prompts that list empty, zero, and missing inputs get safer code | po×1, TC, pbp×3, TC, pd×1, mc×1, pbp×2, ord×1 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | prompts with no edge cases | GitHub Docs: Review AI-generated code |
| u02-l05 | C | The AI forgot zero | Find the missing case or wrong boundary in AI conditions | TC, stb×3, stb+ex×1, TC, cr×3, po×1 | stb+ex (fallback: pick the reason from 3) | `missing-edge-case`, `wrong-condition`, `off-by-one` (boundary `>` vs `>=`) | MDN: Comparison operators |
| u02-l06 | F | Guard it yourself | Add a guard clause for empty or zero input by hand | TC, hf×4, TC, stb×2, fb×1, tib×1 | tib (fallback: pick the best explanation from 4) | `missing-edge-case`, `wrong-condition` | MDN: Control flow and error handling |

**Checkpoint u02-cp:** 13 items: po×4, ttl×2, fb×1, mc×2, pbp×1, stb×2, cr×1.

**Boss u02-boss: Signup form guard.**
1. `bc`: a form that shows an error when the email field is empty.
2. `bc`: reject ages under 13, accept 13 exactly (boundary test), and treat an empty age as missing, not 0.
3. `bc`: every input has a label and the error is announced (axe rules `label`, `aria-valid-attr`).
4. `stb`: find the edge case the AI's validation still misses.

Verified by hidden tests (empty, 0, 12, 13, valid) and axe subset. Free preview: step 1.

---

## u03: Loops and collections

- **Goal:** After this unit you can trace a loop over a list, read objects and JSON, and catch off-by-one and change-while-looping bugs.
- **Prerequisites:** u02.
- **Languages:** JavaScript, Python.
- **Sources:** MDN (arrays, loops and iteration, working with objects, JSON); Python tutorial (lists, dictionaries, `for` statements); CS50P week 2; DeepLearning.AI, AI Python for Beginners (module 2).
- **AI angle:** off-by-one, and changing a list while looping over it.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u03-l01 | H | Lists of things | Arrays (JS) and lists (Python) are ordered; indexes start at 0 | TC, po×3, TC, ttl×2, fb×2, po×1 (Py), stb×1 | none | first item is index 1; last index is `length` | MDN: Arrays; Python tutorial: Lists |
| u03-l02 | H | Doing it again | `for` and `for...of` (JS), `for` (Python) repeat over items | TC, po×3, xr×1, TC, ord×2, fb×2 (1 Py), ttl×1, hf×1 | none | `off-by-one`, infinite loops | MDN: Loops and iteration; Python tutorial: for statements |
| u03-l03 | H | Objects, dicts, and JSON | Key-value data, dot access, and JSON as text | TC, po×3, TC, fb×2, mc×1, TC, po×2 (Py), stb×1 | none | JSON is an object (it is text); missing key gives `undefined` / `KeyError` | MDN: Working with JSON; Python tutorial: Dictionaries |
| u03-l04 | D | Ask for a loop | Tell the AI the input shape, the output, and the empty case | po×1, TC, pbp×3, pd×1, TC, pbp×2, mc×1 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | not giving a sample input | DeepLearning.AI: AI Python for Beginners |
| u03-l05 | C | One too many, one too few | Catch boundary and mutation bugs in AI loops | TC, stb×3 (1 Py), stb+ex×1, TC, cr×2, po×2 | stb+ex (fallback: pick the reason from 3) | `off-by-one`, `mutation-bug`, `overcomplicated` | Python tutorial: Looping techniques |
| u03-l06 | F | Fix the loop | Repair loop bounds and copy-before-change by hand | TC, hf×4 (1 Py), xr×1, stb×2, tib×1, po×1 | tib (fallback: pick the best explanation from 4) | `off-by-one`, `mutation-bug` | MDN: Array.prototype.filter |

**Checkpoint u03-cp:** 14 items: po×4 (2 Py), ttl×2, fb×2, ord×1, pbp×1, stb×2, cr×2.

**Boss u03-boss: Reading list page.**
1. `bc`: render a list of books from a JS array.
2. `bc`: show the count, and "No books yet" when the array is empty.
3. `bc`: a remove button removes exactly the tapped book (test removes item 2 of 3, then the last one).
4. `hf`: fix the off-by-one in the AI's "show first 3" helper.

Verified by hidden DOM tests per step and on-device JavaScriptCore tests for step 4. Free preview: step 1.

---

## u04: Functions and code you didn't write

- **Goal:** After this unit you can trace values through a function, tell `return` from `console.log`, and understand a function the AI wrote before you use it.
- **Prerequisites:** u03.
- **Languages:** JavaScript.
- **Sources:** MDN (functions, `return`, scope); CS50P week 0; freeCodeCamp JS (functions); DeepLearning.AI, Pair Programming with an LLM.
- **AI angle:** understand a function the AI wrote before you use it.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u04-l01 | H | Inputs and outputs | Parameters take values in, `return` sends one value out | TC, po×3, TC, fb×2, ttl×2, po×1, hf×1 | none | parameter names must match argument names | MDN: Functions |
| u04-l02 | H | Return vs log | `console.log` shows a value; only `return` hands it back | TC, po×4, TC, mc×2, ttl×2, stb×1 | none | logging means returning (gives `undefined`) | MDN: return |
| u04-l03 | H | Trace a value | Follow a value line by line through calls and scope | TC, xr×2, po×4, TC, ttl×2, fb×2 | none | `scope-bug` | MDN: Function scope |
| u04-l04 | D | Ask for a function, then read it | Prompt for a function, then skim it: name, inputs, return, edge cases | TC, pbp×2, pd×1, TC, ttl×3, mc×2, ord×1 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | reading every line before the shape; `overcomplicated` | Google: Gemini Code Assist, explain code |
| u04-l05 | C | Catch the AI's function | Find wrong returns, scope leaks, and 40 lines that should be 5 | TC, stb×3, stb+ex×1, TC, cr×3, po×1 | stb+ex (fallback: pick the reason from 3) | `scope-bug`, `missing-edge-case`, `overcomplicated`, return vs log | MDN: Functions (closures and scope) |
| u04-l06 | F | Fix the function | Fix a missing `return` or wrong parameter by hand | TC, hf×4, xr×1, stb×2, tib×1, po×1 | tib (fallback: pick the best explanation from 4) | return vs log, `scope-bug` | MDN: return |

**Checkpoint u04-cp:** 13 items: po×4, ttl×2, fb×2, mc×1, pbp×1, stb×2, cr×1.

**Boss u04-boss: Cart totals.**
1. `bc`: a `subtotal(items)` function and a page that shows it (tests call `window.subtotal` directly and read the DOM).
2. `bc`: a `discount(total, code)` function that returns, never only logs.
3. `bc`: tax and a formatted price, with an empty cart showing `0.00`.
4. `cr`: review the AI's final functions for an overcomplicated or wrong return.

Verified by hidden tests that call the functions and check the DOM. Free preview: step 1.

---

## u05: Telling the AI what to build

- **Goal:** After this unit you can turn a fuzzy idea into a short spec with constraints and examples, and build a page with the AI in small steps.
- **Prerequisites:** u04.
- **Languages:** JavaScript, HTML/CSS.
- **Sources:** Anthropic prompt engineering tutorial; DeepLearning.AI, ChatGPT Prompt Engineering for Developers; Microsoft Learn, GitHub Copilot prompt engineering; Willison.
- **AI angle:** context, examples, and iterating in small steps.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u05-l01 | H | What a spec is | A spec says inputs, outputs, rules, and what "done" looks like | TC, mc×3, TC, ord×2, pbp×2, ttl×1 | none | "make it nice" is a spec | Anthropic prompt tutorial ch. 2 |
| u05-l02 | H | Constraints and examples | Constraints and one worked example remove guessing | TC, pbp×3, TC, fb×2, mc×2, po×1 | none | more words means a better prompt | Anthropic prompt tutorial ch. 7 (using examples) |
| u05-l03 | D | Break it down | Split a feature into small steps the AI can do one at a time | TC, ord×3, pbp×2, TC, pd×1, mc×2 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | asking for the whole app at once | Microsoft Learn: Copilot prompt engineering |
| u05-l04 | D | Build it with the AI | Direct the AI to build a small page that meets a spec | TC, pbp×2, TC, bc×1, mc×2, ttl×2, ord×1 | bc (fallback: pick the prompt from 3, pre-built pages run the same tests) | spec missing a requirement the tests check | MDN: Your first website |
| u05-l05 | C | Did it do what you asked? | Check AI output against each line of the spec | TC, cr×3, stb×2, stb+ex×1, TC, ttl×2 | stb+ex (fallback: pick the reason from 3) | `ignored-requirement*`, `overcomplicated`, `hallucinated-api` | GitHub Docs: Review AI-generated code |
| u05-l06 | F | Iterate, don't restart | Ask for one targeted change, then fix the last detail by hand | TC, pbp×2, pd×1, TC, hf×3, tib×1, po×1 | pd (fallback: pick-from-3 prompts, pre-generated AI replies); tib (fallback: pick the best explanation from 4) | "fix it" prompts; regenerating everything | Willison: using LLMs to write code |

**Checkpoint u05-cp:** 13 items: pbp×4, mc×2, ord×2, ttl×2, cr×2, po×1.

**Boss u05-boss: Habit tracker, one step at a time.** Four `bc` steps, each adds one requirement:
1. Add a habit by name (empty name is rejected).
2. Mark a habit done today.
3. Show a count of habits done today.
4. A reset button that clears today only.

Each step's hidden tests include all earlier steps' tests, so a regression fails. Free preview: step 1.

---

## u06: Save points: Git

- **Goal:** After this unit you can commit before the AI changes things, read its diff, undo what it broke, keep secrets out of the repo, and review its pull request.
- **Prerequisites:** u05 (reading code and specs). Git needs no programming beyond reading diffs.
- **Languages:** Git (commands and terminal output). Diffs show JavaScript.
- **Sources:** Pro Git book; Git reference docs (`git-status`, `git-restore`, `git-revert`, `git-merge`); GitHub Docs (pull requests, `.gitignore`); MIT Missing Semester (version control); Anthropic Academy, Claude Code in Action.
- **AI angle:** commit before the AI changes things, read its diff, undo what it broke, never commit secrets.
- **Verification:** every terminal output shown is real output from running `git` in the pipeline sandbox. Repo states are scripted snapshots.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u06-l01 | H | Save points | A repo stores history; a commit is a save point you can return to | TC, mc×3, TC, ord×2, pbp×2, tib×1 | tib (fallback: pick the best explanation from 4) | Git is a backup service; commits save automatically | Pro Git 1.3: What is Git? |
| u06-l02 | H | status, add, commit | The everyday loop: change, stage, commit | TC, po×3 (`git status`), TC, ord×2, fb×2, po×1 | none | `git add` saves the change; staged vs unstaged | Pro Git 2.2: Recording changes |
| u06-l03 | C | Reading a diff | Read `+` and `-` lines to see what the AI actually changed | TC, ttl×3, po×1, TC, cr×3, stb+ex×1 | stb+ex (fallback: pick the reason from 3) | unrelated changes slipped into a diff; `overcomplicated` | Git docs: git-diff |
| u06-l04 | C | `.gitignore` and secrets | Keep `.env`, keys, and junk out of commits | TC, stb×3, mc×2, TC, fb×2, ttl×1 | none | `exposed-secret`; ignoring a file already tracked does nothing | GitHub Docs: Ignoring files |
| u06-l05 | H | Undo | `restore` throws away uncommitted edits; `revert` undoes a commit safely | TC, mc×2, po×3, TC, ord×2, pbp×1 | none | `wrong-undo*` (rewriting shared history) | Git docs: git-restore, git-revert |
| u06-l06 | H | Branches | Try AI changes on a branch, keep `main` working | TC, ord×2, po×3 (which branch), TC, fb×2, mc×1 | none | a branch is a copy of the folder | Pro Git 3.1: Branches in a nutshell |
| u06-l07 | F | Merging and conflicts | Read conflict markers and write the right resolution | TC, ttl×3, TC, mc×2, hf×3 | none | `conflict-left*` (markers committed); keeping both sides blindly | Pro Git 3.2: Basic merge conflicts |
| u06-l08 | C | Pull requests and GitHub | Push a branch, open a PR, review the AI's PR before merging | TC, ord×2, TC, cr×3, stb+ex×1, tib×1, mc×1 | stb+ex (fallback: pick the reason from 3); tib (fallback: pick the best explanation from 4) | merging without reading; `exposed-secret` in a PR | GitHub Docs: About pull requests |

**Checkpoint u06-cp:** 15 items: po×3, ord×3, mc×3, ttl×2, fb×1, stb×1, cr×2.

**Boss u06-boss: Rescue the repo.** A mini repo where the AI made a mess. No live AI (Git is not a web page), so this boss costs 0 Sparks.
1. `ord`: commit the working state before letting the AI refactor.
2. `cr`: read the AI's diff and tap the unrelated change it slipped in.
3. `stb`: find the committed `.env` and pick the fix (untrack it, add it to `.gitignore`, rotate the key).
4. `mc`: pick the right undo for a bad commit already pushed (`revert`, not a history rewrite).
5. `hf`: resolve the merge conflict.
6. `cr`: approve or reject the final PR.

Verified by running each answer's commands on the scripted repo snapshot in the sandbox and comparing the resulting tree and log with the expected state. Free preview: step 1.

---

## u07: Errors and debugging

- **Goal:** After this unit you can read an error message and stack trace, reproduce a bug, and ask the AI for a targeted fix instead of "fix it".
- **Prerequisites:** u04.
- **Languages:** JavaScript, Python.
- **Sources:** MDN (JavaScript error reference, `try...catch`, console); Python tutorial (errors and exceptions); CS50P week 3; MIT Missing Semester (debugging).
- **AI angle:** a targeted fix request (error + code + expected result), and fixes that hide errors instead of solving them.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u07-l01 | H | Read the error | An error names a type, a message, and a line | TC, mc×3, TC, ttl×2, po×3 (2 Py), stb×1 | none | errors are noise to skip; `TypeError` vs `ReferenceError` | MDN: JavaScript error reference |
| u07-l02 | H | Stack traces | A stack trace lists the calls that led to the error; start at your own code | TC, ttl×3, xr×1, TC, ord×2, mc×2, po×1 (Py) | none | the top line is always the cause | Python tutorial: Errors and exceptions |
| u07-l03 | H | Log and reproduce | Log values to see what is really there; write exact steps to reproduce | TC, po×3, TC, ord×2, mc×2, ttl×1, hf×1 | none | "it works on my machine"; logging the wrong value | MDN: console.log() |
| u07-l04 | D | Ask for a targeted fix | A fix request includes the error, the code, and what you expected | TC, pbp×3, pd×1, TC, mc×2, ord×1, pbp×1 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | "fix it" prompts; pasting only the error | DeepLearning.AI: Pair Programming with an LLM |
| u07-l05 | C | Fixes that hide the bug | Catch AI fixes that swallow errors or invent functions | TC, po×2 (`try`/`except`), TC, stb×2, stb+ex×1, cr×3 | stb+ex (fallback: pick the reason from 3) | `swallowed-error*`, `hallucinated-api`, `scope-bug` | MDN: try...catch |
| u07-l06 | F | Debug it yourself | Use the error and trace to fix the real line by hand | TC, hf×4 (1 Py), xr×1, stb×2, tib×1, po×1 | tib (fallback: pick the best explanation from 4) | `swallowed-error*`, `type-coercion`, `missing-edge-case` | Python tutorial: Handling exceptions |

**Checkpoint u07-cp:** 13 items: mc×3, ttl×3, po×2 (1 Py), pbp×1, ord×1, stb×2, cr×1.

**Boss u07-boss: Broken weather card.** Starts from a supplied page that throws.
1. `mc`: what does this console error mean?
2. `ttl`: tap the frame in the stack trace that is your code.
3. `pbp`: pick the targeted fix prompt.
4. `bc` (fix mode): prompt the AI to fix the supplied page; hidden tests must pass and the page must log no uncaught errors.
5. `cr`: review the AI's patch (does it hide the error with an empty `catch`?).

Verified by hidden tests plus an uncaught-error listener in the test script. Free preview: step 1.

---

## u08: How apps talk

- **Goal:** After this unit you can follow a request from client to server and back, read status codes and JSON, and fix data that shows up empty because of a missing `await`.
- **Prerequisites:** u04, u07.
- **Languages:** JavaScript.
- **Sources:** MDN (HTTP overview, HTTP response status codes, Fetch API, `async function`, `await`); CS50x week 8; Full Stack Open parts 0 and 2.
- **AI angle:** why your data shows up empty (missing `await`, unhandled errors), and outdated fetch patterns.
- **Build Challenge note:** pages have no network. The hidden test script stubs `fetch` with fixed responses (success, slow, 404, 500).

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u08-l01 | H | Client and server | The browser asks, the server answers; what runs where | TC, ord×3, mc×3, TC, ttl×2 | none | the frontend can read the database directly | MDN: An overview of HTTP |
| u08-l02 | H | Status codes and JSON | Read methods, status codes, and a JSON body | TC, mc×3, TC, fb×2, po×2, ttl×1 | none | 200 means the data is right; 404 vs 500 | MDN: HTTP response status codes |
| u08-l03 | H | Waiting for data | `async`/`await` waits for a promise; code after it runs later | TC, po×3, xr×1, TC, ord×2, fb×2, stb×1 | none | `missing-await`; code runs in the order written | MDN: async function |
| u08-l04 | D | Ask the AI to fetch data | Tell the AI the endpoint shape, loading state, and error case | TC, pbp×3, pd×1, TC, bc×1, mc×3 | pd (fallback: pick-from-3 prompts, pre-generated AI replies); bc (fallback: pick the prompt from 3, pre-built pages run the same tests) | forgetting the error case in the prompt | MDN: Using the Fetch API |
| u08-l05 | C | Why is my data empty? | Catch missing `await`, unchecked `response.ok`, and old patterns | TC, stb×3, stb+ex×1, TC, cr×3, po×1 | stb+ex (fallback: pick the reason from 3) | `missing-await`, `unhandled-promise`, `outdated-api*` | MDN: Response.ok |
| u08-l06 | F | Handle loading and errors | Add `await`, check `response.ok`, and show an error by hand | TC, hf×4, stb×2, TC, tib×1, po×2 | tib (fallback: pick the best explanation from 4) | `missing-await`, `unhandled-promise` | MDN: Promise.prototype.catch() |

**Checkpoint u08-cp:** 13 items: po×3, ord×2, mc×2, fb×1, ttl×1, pbp×1, stb×2, cr×1.

**Boss u08-boss: Quote of the day card.**
1. `bc`: show the quote from the (stubbed) API.
2. `bc`: show a loading state while waiting (stub delays the response).
3. `bc`: show a friendly error on a 500 response instead of a blank card.
4. `bc`: a retry button that loads again.

Verified by hidden tests that swap the `fetch` stub per scenario. Free preview: step 1.

---

## u09: Packages and dependencies

- **Goal:** After this unit you can tell what a package is, read a version range, and catch made-up packages and outdated APIs before you install them.
- **Prerequisites:** u07.
- **Languages:** JavaScript, Python.
- **Sources:** npm Docs (`package.json`, semantic versioning); Python Packaging User Guide (installing packages); Python docs (`venv`, `import`); MIT Missing Semester (packaging); USENIX Security 2025 package hallucination study.
- **AI angle:** made-up packages ("slopsquatting") and outdated APIs.
- **Verification:** "does this package exist" answers are checked against a pinned snapshot of npm and PyPI package names taken at pipeline time. Fake package names are clearly invented and are checked to be unregistered.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u09-l01 | H | What a package is | A package is someone else's code you install and import | TC, mc×3, TC, ord×2, fb×2 (1 Py), ttl×1 | none | packages are part of the language; installing means importing | Python Packaging User Guide: Installing packages |
| u09-l02 | H | Versions and lock files | Read `^`, `~`, and pinned versions; why lock files exist | TC, mc×3, fb×2, TC, ttl×2, ord×1 | none | `^1.4.0` allows `2.0.0` | npm Docs: About semantic versioning |
| u09-l03 | D | Ask for packages wisely | Ask for real, maintained packages, or none when the standard library works | TC, pbp×3, pd×1, TC, mc×2, pbp×2 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | "add a package for that" for a 3-line task | GitHub Docs: Review AI-generated code |
| u09-l04 | C | Does this package exist? | Check a suggested package before installing it | TC, stb×3 (1 Py), stb+ex×1, TC, mc×2, cr×2 | stb+ex (fallback: pick the reason from 3) | `hallucinated-package*`, typo-squat names | USENIX Security 2025: package hallucinations |
| u09-l05 | C | Outdated APIs | Spot calls that were removed or changed in newer versions | TC, stb×2, po×2 (1 Py), TC, cr×2, mc×2 | none | `outdated-api*`, `hallucinated-api` | Python docs: What's New (removals); MDN: Deprecated features |
| u09-l06 | F | Fix the imports | Fix a wrong import, package name, or outdated call by hand | TC, hf×4 (1 Py), stb×2, tib×1, po×1 | tib (fallback: pick the best explanation from 4) | `hallucinated-package*`, `outdated-api*` | Python tutorial: Modules |

**Checkpoint u09-cp:** 13 items: mc×4, fb×2, ttl×1, ord×1, pbp×1, stb×2, cr×2.

**Boss u09-boss: Dependency audit.** The AI set up a small project with `package.json` and `requirements.txt`. No live AI (not a web page), 0 Sparks.
1. `ttl`: tap the dependency that does not exist.
2. `mc`: pick the real package that does the job.
3. `cr`: review the AI's code that uses an outdated API.
4. `hf`: update the call (JS, tests run on device).
5. `ord`: order the safe install steps (check the name, pin the version, install, run tests).

Verified against the pinned registry snapshot and sandbox runs. Free preview: step 1.

---

## u10: Tests: proof it works

- **Goal:** After this unit you can read a test as a spec, pick good test cases, and catch an AI that deletes, skips, or weakens tests to make them pass.
- **Prerequisites:** u04, u07.
- **Languages:** JavaScript (`node:test` style asserts), Python (`assert`, pytest style).
- **Sources:** Node.js docs (`node:test`, `assert`); Python docs (`unittest`, `assert` statement); pytest docs; CS50P week 5; Full Stack Open part 4.
- **AI angle:** the AI deletes or skips tests; verify before you ship.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u10-l01 | H | What a test is | A test runs code with an input and checks the expected output | TC, po×3 (pass or fail?), TC, mc×2, fb×2, ttl×1 | none | a test that runs is a test that checks | Node.js docs: Test runner |
| u10-l02 | H | Good test cases | Test the normal case, the edges, and the bad input | TC, mc×2, ttl×2, TC, fb×2, ord×1, po×1 (Py) | none | `missing-edge-case`; one test is enough | pytest docs: Getting started |
| u10-l03 | H | Tests as a spec | Read tests to learn what code must do | TC, po×3, xr×1, TC, ttl×2, mc×2, ord×1 | none | tests describe how code works inside | Python docs: unittest |
| u10-l04 | D | Ask the AI for tests | Ask for named cases, edge cases, and tests that fail first | TC, pbp×3, pd×1, TC, mc×2, ttl×2 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | "write tests" with no cases named | Anthropic: Claude Code best practices (test first) |
| u10-l05 | C | The AI deleted the test | Catch skipped, deleted, and always-true tests in an AI PR | TC, cr×3, stb×2, stb+ex×1, TC, ttl×2 | stb+ex (fallback: pick the reason from 3) | `skipped-test*`, `weak-assertion*`, changed expected value | GitHub Docs: Review AI-generated code |
| u10-l06 | F | Write the missing check | Add the assertion that catches the bug, by hand | TC, hf×4 (1 Py), stb×1, tib×1, po×2 | tib (fallback: pick the best explanation from 4) | `weak-assertion*`, `missing-edge-case` | Node.js docs: assert |

**Checkpoint u10-cp:** 13 items: po×3 (1 Py), mc×2, ttl×2, fb×1, ord×1, pbp×1, stb×1, cr×2.

**Boss u10-boss: Prove the cart works.** JS only, so every step runs on device. No live AI, 0 Sparks.
1. `mc`: read the failing test output and pick what broke.
2. `cr`: the AI's PR "fixes" it by changing the expected value. Reject it and tap the line.
3. `hf`: write the missing edge case test (must fail on the buggy code and pass on the fixed code).
4. `hf`: fix the implementation so all tests pass.
5. `pbp`: pick the prompt that tells the AI not to touch the tests.

Verified by running the tests in JavaScriptCore against known-good and known-bad implementations. Free preview: step 1.

---

## u11: Data, logins, and secrets

- **Goal:** After this unit you can read a simple SQL query, spot SQL injection and unsafe HTML, explain what a login does, and keep API keys out of frontend code.
- **Prerequisites:** u08.
- **Languages:** SQL (SQLite), JavaScript, HTML.
- **Sources:** SQLite docs (`SELECT`); OWASP Cheat Sheets (SQL Injection Prevention, XSS Prevention, Session Management, Secrets Management); OWASP Top 10; OWASP Top 10 for LLM Applications (LLM05); MDN (`textContent`, HTTP cookies); CS50x weeks 7 and 9.
- **AI angle:** insecure defaults, leaked keys, and trusting the client. Vendor studies (Veracode, GitGuardian) are cited as "one study found".

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u11-l01 | H | Tables, rows, and queries | A database stores rows in tables; `SELECT ... WHERE` reads them | TC, po×3 (SQL), TC, fb×2 (SQL), ttl×2, ord×1 | none | a database is a big JSON file | SQLite docs: SELECT |
| u11-l02 | C | SQL injection | Text glued into a query can change the query | TC, po×2 (what query runs), TC, stb×3, stb+ex×1, mc×1, ttl×1 | stb+ex (fallback: pick the reason from 3) | `injection`, `unvalidated-input` | OWASP: SQL Injection Prevention Cheat Sheet |
| u11-l03 | H | What a login does | Passwords are checked on the server; a session or token says who you are | TC, ord×3, mc×3, TC, ttl×2 | none | the browser decides who is logged in | OWASP: Session Management Cheat Sheet |
| u11-l04 | C | Never trust the client | Catch AI code that trusts the browser or puts user text into HTML | TC, cr×3, stb×2, TC, mc×2, stb+ex×1 | stb+ex (fallback: pick the reason from 3) | `trusting-client*`, `missing-auth-check*`, `injection` (XSS via `innerHTML`) | OWASP: Cross Site Scripting Prevention Cheat Sheet |
| u11-l05 | H | Keys and env vars | Keys live on the server in environment variables, never in frontend code | TC, stb×3, mc×2, TC, fb×2, ttl×1 | none | `exposed-secret`; a hidden env var in frontend code is private | OWASP: Secrets Management Cheat Sheet |
| u11-l06 | F | Ask for safe code, then fix it | Prompt for secure defaults, then fix unsafe lines by hand | TC, pbp×2, pd×1, TC, hf×4 (2 SQL), tib×1 | pd (fallback: pick-from-3 prompts, pre-generated AI replies); tib (fallback: pick the best explanation from 4) | `injection`, `exposed-secret`, `unvalidated-input` | OWASP Top 10: A03 Injection |

**Checkpoint u11-cp:** 14 items: po×2 (SQL), fb×1 (SQL), mc×3, ord×1, ttl×1, pbp×1, stb×3, cr×2.

**Boss u11-boss: Private notes page.**
1. `bc`: a notes page that shows notes safely (the test adds a note containing `<img src=x onerror=...>` and checks no element is created).
2. `bc`: a login form with labeled inputs and a clear error message (axe `label`), with no secret-like strings anywhere in the page.
3. `cr`: review the AI's server query (string-built SQL) and tap the line.
4. `hf`: rewrite it as a parameterized query.

Verified by hidden DOM tests, the secret-pattern quality check, axe subset, and SQLite runs in the pipeline for step 4 (graded on device by normalized match). Free preview: step 1.

---

## Totals

Graded counts exclude teach cards and Code X-ray. Live Sparks assume one attempt per live exercise. Boss Sparks assume one attempt per `bc` step (3 each).

| Unit | Lessons | Graded in lessons | Teach cards | Checkpoint | Boss steps | Graded total | Live AI in lessons | Sparks, lessons (live) | Sparks, boss (live) |
|---|---|---|---|---|---|---|---|---|---|
| u01 | 6 | 50 | 12 | 13 | 4 | 67 | 3 (pd, stb+ex, tib) | 3 | 9 |
| u02 | 6 | 51 | 13 | 13 | 4 | 68 | 3 (pd, stb+ex, tib) | 3 | 9 |
| u03 | 6 | 51 | 12 | 14 | 4 | 69 | 3 (pd, stb+ex, tib) | 3 | 9 |
| u04 | 6 | 51 | 11 | 13 | 4 | 68 | 3 (pd, stb+ex, tib) | 3 | 9 |
| u05 | 6 | 48 | 12 | 13 | 4 | 65 | 5 (pd×2, bc, stb+ex, tib) | 7 | 12 |
| u06 | 8 | 64 | 16 | 15 | 6 | 85 | 4 (stb+ex×2, tib×2) | 4 | 0 |
| u07 | 6 | 50 | 11 | 13 | 5 | 68 | 3 (pd, stb+ex, tib) | 3 | 3 |
| u08 | 6 | 49 | 12 | 13 | 4 | 66 | 4 (pd, bc, stb+ex, tib) | 6 | 12 |
| u09 | 6 | 48 | 11 | 13 | 5 | 66 | 3 (pd, stb+ex, tib) | 3 | 0 |
| u10 | 6 | 48 | 11 | 13 | 5 | 66 | 3 (pd, stb+ex, tib) | 3 | 0 |
| u11 | 6 | 48 | 12 | 14 | 4 | 66 | 4 (pd, stb+ex×2, tib) | 4 | 6 |
| **Total** | **68** | **558** | **133** | **147** | **49** | **754** | **38** | **42** | **69** |

Notes:
- The Sparks columns count live calls only. Free learners also spend 1 Spark per pool item (stb, cr), about 3 per lesson, so with 10 Sparks a day a free learner does about 2 lessons with full AI exercises per day. Units u06, u09, and u10 have boss levels with no live AI.
- Pools are sized from these counts (3 times the slots, never below the `07-content-pipeline.md` targets), so the generated item count is well above the 754 graded slots.

## Content production order

1. **u01** first: it is the vertical slice (teach cards, nearly every static type, Prompt Duel, Explain, and Teach It Back in lessons, the checkpoint, and a Build Challenge boss). Existing `t1-u2` samples (`po_t1u2_*`, `ttl_t1u2_*`) are re-tagged to `u01`.
2. **u02, u03, u04**: the JavaScript foundation the later units rely on. u03 also proves the Python path (sandbox runs, normalized-match Hand Fix).
3. **u05**: the first unit with a Build Challenge in a lesson. Build the Build Challenge definition format and fallback pages here.
4. **u06 (Git)**: needs the scripted repo snapshots and `git` sandbox runner; author it once that runner exists.
5. **u07, u08**: u08 needs the `fetch` stub in the test harness; u07 needs the Build Challenge fix mode (supplied starter page).
6. **u09, u10**: need the pinned registry snapshot (u09) and the on-device test runner for learner-written tests (u10).
7. **u11** last: SQL runner in the sandbox, security quality checks, and the most review time.

## Assumptions and open questions

Decided here to keep moving (simplest option). Each needs the owner's confirmation and should be added to `00-decisions.md`.

1. **Pool items and Sparks.** Resolved 2026-12-03: kept as designed. Pool items cost free users 1 Spark each (see `08-monetization.md`).
2. **6 lessons per unit** (8 for Git), giving 68. Each lesson has 8 or 9 graded items plus 1 to 3 teach cards (about 10 screens, 4 to 6 minutes; lessons with a Build Challenge run closer to 8).
3. **Teach cards and Code X-ray do not count** toward the 8 to 15 exercises per lesson. A lesson is capped at 15 screens in total.
4. **Teach card is a new type** (`teachCard`, prefix `tc`): title, 2 to 3 sentences, code lines, language, optional verified output. It needs a schema in `05-exercise-types.md` and `12-data-models.md`.
5. **`stb+ex`** is a lesson-ref flag (`explain: true`) on a normal `stb` item, not a separate type.
6. **New bug tags:** `ignored-requirement`, `wrong-undo`, `conflict-left`, `swallowed-error`, `outdated-api`, `hallucinated-package`, `skipped-test`, `weak-assertion`, `trusting-client`, `missing-auth-check`.
7. **Build Challenge fix mode** (u07 boss): the AI receives a supplied starter page plus the learner's prompt. Not yet in `05-exercise-types.md`.
8. **Build Challenge with `fetch`** (u08 lesson and boss): the test script stubs `fetch`, since pages have no network.
9. **Boss levels mix live and static steps.** Non-web bosses (u06, u09, u10) have no live AI and cost 0 Sparks. Boss steps follow the normal heart rules, and the boss step id pattern is `<prefix>_<unit>_<nnnn>` like any exercise. A lesson `step` value of `boss` is needed in the data model.
10. **Boss pass rule:** every step must pass (Build Challenge steps pass when all their tests pass). Not specified elsewhere.
11. **Real package names** (u09) are allowed in examples even though the pipeline bans brand names, because the lesson is about real registries.
12. **Python Hand Fix** is graded on device by normalized match only (no on-device Python runtime). Every accepted variant is still verified in the sandbox.
13. **Checkpoint pass at 80%** rounds up: 11 of 13, 12 of 14, 12 of 15.
