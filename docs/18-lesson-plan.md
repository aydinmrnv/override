# Lesson plan (launch units)

Lesson-by-lesson outline for the 12 launch units of the concept-first path (decided 2026-12-04, see `00-decisions.md`, "Concept-first adaptive path"). This is the authoring spec: the pipeline turns each row into lesson JSON and generation specs. The unit graph, rhythm, learner profiles, and sources come from `04-curriculum.md`. Exercise types and how each is verified come from `05-exercise-types.md`. Spark costs come from `00-decisions.md` (planning round 2) and `08-monetization.md`.

Rewritten for the unit graph in issue #110. It replaces the old 11-unit coding-first plan (variables, loops, functions, and Hand Fix).

## How to read this doc

- One section per unit: a header (goal, prerequisites, skippable by, examples, sources, AI angle, tool family, verification), a lesson table, a checkpoint, a quick check pool (skippable units only), and a boss level.
- **Step** is the lesson's main place in the 4-step rhythm and maps to the lesson `step` field in `12-data-models.md`. Most lessons also touch the other steps briefly.

  | Letter | Rhythm step | `step` value today | Proposed (open question 28) |
  |---|---|---|---|
  | **L** | 1. Learn the idea | `learnByHand` | `learnIdea` |
  | **D** | 2. Direct the AI | `directAI` | `directAI` |
  | **C** | 3. Check the AI | `checkAI` | `checkAI` |
  | **F** | 4. Fix it with the AI | `fixByHand` | `fixWithAI` |

- **Sequence** is the exercise order inside the lesson. `srt×3` means three Sort It items in a row. `TC` is a teach card. A language tag like `(SQL)` marks items whose code is not in the unit's main example language.
- **[TF]** marks an item that varies by tool family (see "Tool family variants" below). Only `u04` (reading project files), `u05` (Git), and `u12` (deploying) have them.
- **Graded** counts every item except `TC` and `xr` (both ungraded). Target: 8 graded items per lesson, at most 15 screens in total, 3 to 8 minutes.
- **Live AI** lists the live exercises in the lesson and the pre-generated fallback served when the learner is out of Sparks or the daily AI cap is hit.
- **Targets** are bug tags from the taxonomy in `05-exercise-types.md`, plus misconceptions in plain words. Tags marked with `*` are proposed new tags (see "Assumptions and open questions" at the end).
- **basedOn** is the primary source the lesson cites. Full URLs live in the lesson JSON and are link-checked by the pipeline. Lessons cite sources, they never copy them.

### Ids

Per `00-decisions.md` ("Exercise ids and units") and `12-data-models.md`.

| Thing | Pattern | Example |
|---|---|---|
| Unit | `u01` to `u12` | `u05` |
| Lesson | `<unit>-l<nn>` | `u05-l03` |
| Checkpoint | `<unit>-cp` | `u05-cp` |
| Boss level | `<unit>-boss` | `u05-boss` |
| Exercise | `<prefix>_<unit>_<nnnn>` | `srt_u02_0001` |

### Type prefixes

| Prefix | Type (`type` field) | Graded | Live AI | Sparks |
|---|---|---|---|---|
| `tc` | Teach Card (`teachCard`) | No | No | 0 |
| `srt` | Sort It (`sortIt`) | Yes | No | 0 |
| `ptf` | Pick the File (`pickTheFile`) | Yes | No | 0 |
| `ord` | Order the Steps (`orderSteps`), also "trace the request" | Yes | No | 0 |
| `mc` | Multiple Choice (`multipleChoice`), also "diagnose the symptom" | Yes | No | 0 |
| `po` | Predict the Output (`predictOutput`) | Yes | No | 0 |
| `ttl` | Tap the Line (`tapTheLine`) | Yes | No | 0 |
| `fb` | Fill the Blank (`fillBlank`) | Yes | No | 0 |
| `pbp` | Pick the Better Prompt (`pickBetterPrompt`) | Yes | No | 0 |
| `stb` | Spot the Bug (`spotTheBug`), Find / Diagnose / Fix modes | Yes | No | Pool item (see Sparks reminder) |
| `stb+ex` | Spot the Bug with the live Explain step (a `spotTheBug` pool ref with a proposed `explain: true` field, see assumption 16) | Yes | Yes | 1 |
| `cr` | Code Review (`codeReview`) | Yes | No | Pool item (see Sparks reminder) |
| `pd` | Prompt Duel (`promptDuel`), id names the goal | Self-judged + advisory score | Yes | 1 |
| `bc` | Build Challenge (`buildChallenge`), id names the challenge definition | Yes (deterministic tests) | Yes | 3 per attempt |
| `tib` | Teach It Back (`teachItBack`) | Yes (fixed rubric) | Yes | 1 |
| `xr` | Code X-ray (`codeXray`), pre-computed trace | No | No | 0 |
| `hf` | Hand Fix (`handFix`), code keyboard. **Later**: not used in this plan | Yes | No | 0 |

### Lesson anatomy

1. **Teach card** right before each new idea: 2 to 3 sentences plus an optional tiny example (max 6 lines). Any output shown on a teach card is produced by running the code, like Predict the Output.
2. **Learn the idea** exercises on that idea: `srt`, `ptf`, `ord`, `mc`, and `po`, `ttl`, `fb`, `xr` where reading a few lines helps.
3. **AI exercises**: the AI wrote this code, diff, config, or prompt (`pbp`, `pd`, `stb`, `cr`).
4. **Fix**: end on a fix beat (`stb` Fix mode: pick the right fix or follow-up prompt, or `pbp` for the follow-up request) or an explain beat (`tib`) when the lesson's idea allows it.

A lesson can repeat steps 1 and 2 for a second idea. Lessons unlock in order inside a unit.

### Where the live types sit

`04-curriculum.md` places Prompt Duel in step 2 and Build Challenge in the boss level. Teach It Back and Spot the Bug Explain have no rhythm step yet (open question 32 in `00-decisions.md`). This plan picks the simplest placement: `stb+ex` appears in **C** lessons (explain the bug you just found) and `tib` in **F** lessons (explain why the fix works). Build Challenge is used only in boss levels, never in lessons. If open question 32 lands differently, only the Live AI column and the sequences that hold `stb+ex` or `tib` change.

### Sparks reminder

Prompt Duel 1, Teach It Back 1, Spot the Bug Explain 1, Build Challenge 3 per attempt. Free: 10 Sparks per day. Paid: 1,500 per month. When the learner has no Sparks, or the free daily AI cap is hit, the exercise runs its pre-generated fallback and no Spark is charged. Pool items (`stb`, `cr`) cost free users 1 Spark each, as designed in `08-monetization.md` (confirmed 2026-12-03); paid users draw them from the monthly grant. A free learner out of Sparks can skip a pool item (no XP, no heart lost). Checkpoints and quick checks never use live AI.

**Pool items in checkpoints.** A checkpoint is also the test-out path, so a free learner with no Sparks must still be able to pass it. This plan counts a skipped item as a wrong answer (no doc says otherwise) and caps each checkpoint's pool items (`stb`, `cr`) at the number of items it can miss and still pass at 80%: 2 in checkpoints of 12 to 14 items, 3 in the 15-item `u05` checkpoint. A learner who skips every pool item can still pass by getting every other item right. A checkpoint therefore costs a free learner at most 2 Sparks (3 for `u05`).

### Tool family variants

The setup answers give each learner a tool family: **app builder** (Lovable, Bolt, Replit, v0, AI chat) or **editor and terminal** (Cursor, Windsurf, Claude Code, Codex). See `04-curriculum.md`. It changes examples only, never the lesson's goal or what counts as correct.

- An item marked **[TF]** is authored twice, as two separate items with the same goal and the same `concepts` (open question 31): one for app builder, one for editor and terminal. Ids use the normal pattern; the lesson ref names both.
- **`u04`, reading project files:** Pick the File trees differ. App builder trees look like an exported builder project (a `src/` folder, and a `supabase/` or `server/` folder the builder made); editor and terminal trees look like a project made with a framework's starter command, with config files at the root.
- **`u05`, Git:** only teach cards vary. App builder cards show the builder's version history and GitHub sync next to the same Git idea; editor and terminal cards show the terminal. Every graded Git item is the same for everyone (real `git` output), as `04-curriculum.md` requires.
- **`u12`, deploying:** the steps to publish differ (the builder's publish button and its settings page vs pushing to a host that deploys from Git and setting variables in the host's dashboard). Teach cards, Order the Steps, and Pick the File items vary.
- **Learners with no tool family** (Starters who have only chatted with an AI) get the app builder variant.
- **Checkpoints, quick checks, and boss levels are tool-neutral.** They test the idea, so they never use [TF] items.

### Quick checks

A quick check is offered for each unit before the learner's start unit (`04-curriculum.md`): `u01` for Builders and Shippers, `u02` to `u08` for Shippers. `u09` to `u12` are never offered as quick checks.

- **Pool:** each skippable unit has a quick check pool of 10 items. They are items from the unit's checkpoint, so they are authored and verified once.
- **Draw:** the app draws 5 items at random from the pool. 4 of 5 correct (80%) marks the unit as skipped. A retake draws again.
- **Coverage:** every lesson's main idea appears in the pool at least once.
- **Types:** only types that never cost Sparks (`srt`, `ptf`, `ord`, `mc`, `po`, `ttl`, `fb`, `pbp`). No `stb` or `cr` (pool items that cost free learners a Spark), no live AI, no [TF] items.

### How the pipeline consumes this doc

1. Each unit header becomes `content/units/uNN.json` (concepts, `basedOn`, prerequisites, skippable by, lesson ids, checkpoint and boss ids).
2. Each lesson row becomes `content/lessons/uNN-lNN.json`. The sequence expands into exercise refs: `TC` and `xr` become static ids; `srt`, `ptf`, `ord`, `mc`, `pbp` become static ids; `po`, `ttl`, `fb` become static ids or pool refs (concept + difficulty); `stb` and `cr` become pool refs; `stb+ex` becomes a `spotTheBug` pool ref with `explain: true` (assumption 16); live types become goal or challenge ids with a fallback id. [TF] items become a `static` or `teachCard` ref with two variant ids (assumption 4).
3. The sequence counts per type feed `content/generation/specs/uNN.json`. Each pool is sized at 3 times the slots that use it (lessons + checkpoint), and never below the per-unit targets in `07-content-pipeline.md`, so replays rarely repeat items.
4. Every item passes verification (`pnpm content verify`) and owner review before it ships. Each unit header says how its items are verified, using the checks in `05-exercise-types.md` and `07-content-pipeline.md`.
5. The **Targets** column becomes the `bugType` list for generated `stb` and `cr` items in that lesson.
6. Each checkpoint marks its 10 quick check items (`quickCheck: true`, see open questions).

### Verification by kind of example

The concept-first units show more than JavaScript. Every graded answer is still checked by running something or by a structural check plus owner review, never by a live AI answer.

| Example | How the answer is verified |
|---|---|
| JavaScript and HTML | Run in the Node sandbox (Predict the Output, Spot the Bug test harness), ESLint, axe-core in Playwright for HTML |
| `fetch` and HTTP | Run in Node with a stubbed `fetch` that returns fixed responses (success, slow, 404, 500). No network |
| Server routes | The route handler runs in Node in the sandbox and is called with scripted test requests |
| SQL | Run in SQLite in the sandbox. Postgres-only ideas (row-level security) use `mc`, `srt`, and `ttl` only, so nothing needs Postgres |
| Git | Real `git` in the sandbox on scripted repo snapshots. Terminal output shown is real output |
| `.gitignore` | `git check-ignore` on the scripted snapshot |
| Environment variables | The JavaScript test harness runs the code with and without the variable set |
| Packages | Checked against a pinned snapshot of npm package names taken at pipeline time. Fake names are clearly invented and checked to be unregistered |
| `srt`, `ptf`, `mc`, plain-language `ord`, `pbp` | Structural checks from `05-exercise-types.md` plus owner review (every item is reviewed) |

---

## u01: What the AI is actually doing

- **Goal:** After this unit you know that the AI predicts likely text from what is in its context, why it sounds sure when it is wrong, and that nothing counts as working until you have seen it run.
- **Prerequisites:** none. **Skippable by:** Builder, Shipper (quick check).
- **Examples:** plain language and short JavaScript.
- **Sources:** Anthropic docs (context windows, reducing hallucinations); Anthropic prompt engineering tutorial ch. 8; Willison, "Here's how I use LLMs to help me write code"; GitHub Docs, "Review AI-generated code".
- **AI angle:** confident and wrong. If you haven't seen it run, it doesn't work.
- **Tool family:** no variants.
- **Verification:** JavaScript items run in the Node sandbox; plain-language items are structural plus owner review.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u01-l01 | L | A very good guesser | The AI predicts likely next text; it does not look things up or run code unless a tool does | TC, mc×3, TC, srt×2, po×2, mc×1 | none | "the AI checked this"; "it knows my project" | Anthropic docs: Reducing hallucinations |
| u01-l02 | L | What the AI can see | Tokens and the context window: what is not in the window, the AI cannot see | TC, mc×2, srt×2, TC, ord×1, mc×2, pbp×1 | none | "it remembers everything I said"; long chats lose early details | Anthropic docs: Context windows |
| u01-l03 | L | Confident and wrong | A sure tone is not evidence; made-up functions read like real ones | TC, po×3, TC, mc×2, ttl×1, stb×2 | none | `hallucinated-api`, `type-coercion` | Anthropic prompt tutorial ch. 8 (avoiding hallucinations) |
| u01-l04 | D | Ask so you can check | Ask for exact values and a way to check the result | TC, pbp×3, pd×1, TC, pbp×2, mc×2 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | vague prompts; "the AI will guess what I meant" | Anthropic prompt tutorial ch. 2 (be clear and direct) |
| u01-l05 | C | If you haven't seen it run | Predict, then run; a claim of "tested" is not a test | TC, po×2, stb×2, stb+ex×1, TC, cr×2, mc×1 | stb+ex (fallback: pick the reason from 3) | `hallucinated-api`, `type-coercion`, `missing-edge-case` | Willison: using LLMs to write code |
| u01-l06 | F | Send it back with proof | A follow-up that says what you ran, what you saw, and what you expected | TC, stb×3, TC, pbp×3, mc×1, tib×1 | tib (fallback: pick the best explanation from 4) | "it doesn't work" follow-ups; regenerating everything | GitHub Docs: Review AI-generated code |

**Checkpoint u01-cp:** 13 items: mc×4, po×2, srt×2, ord×1, pbp×1, ttl×1, stb×1, cr×1. Pass at 80% (11 of 13). No live AI.

**Quick check pool:** 10 items: mc×4 (l01, l02, l03, l06), srt×2 (l01, l02), po×2 (l03, l05), ord×1 (l02), pbp×1 (l04).

**Boss u01-boss: Check the AI's tip splitter.** The learner directs the AI to build a one-page tip calculator and checks every claim it makes.
1. `bc`: show the bill total from two number inputs (the test types 20 and 5 and expects `25`, not `205`).
2. `bc`: add a tip percent field and split by number of people, shown with 2 decimals.
3. `cr`: the AI says "tested and working". Review its final page (approve or name the problem line).
4. `pbp`: pick the follow-up that reports what you ran, what you saw, and what you expected.

Verified by hidden test scripts per `bc` step, a pre-authored `cr` item, and an authored `pbp` item. Free preview: step 1.

---

## u02: Anatomy of an app

- **Goal:** After this unit you can name the frontend, backend, and database of an app, say where a piece of it lives, and trace one tap from the button to the database and back.
- **Prerequisites:** none. **Skippable by:** Shipper (quick check).
- **Examples:** plain language, with short HTML, JavaScript, and SQL snippets to point at.
- **Sources:** MDN (how the web works, client-server overview); CS50x week 8; Full Stack Open part 0.
- **AI angle:** the AI builds every part. Know which part you're looking at.
- **Tool family:** no variants (project trees here are generic web apps).
- **Verification:** structural plus owner review for `srt`, `ptf`, `ord`, `mc`, `pbp`; code items run in the Node sandbox.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u02-l01 | L | Three parts | An app has a frontend (what you see), a backend (logic and rules), and a database (what is saved) | TC, srt×3, TC, mc×2, ptf×2, srt×1 | none | "the app is one program"; the database is a file in the app | MDN: How the web works |
| u02-l02 | L | What runs where | Frontend code runs on the user's device and anyone can read it; backend code runs on a server | TC, srt×2, mc×2, TC, ttl×2, mc×2 | none | the frontend can safely hold a key; users can't see frontend code | MDN: Client-server overview |
| u02-l03 | L | The journey of one tap | Trace the request: button, request, server, database, response, screen update | TC, ord×3, TC, mc×2, ord×1, srt×2 | none | the button talks to the database directly | Full Stack Open part 0 |
| u02-l04 | D | Name the part | Tell the AI which part to change, and say what the other parts already do | TC, pbp×3, pd×1, TC, pbp×2, srt×1, mc×1 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | "make it save" with no part named | CS50x week 8 |
| u02-l05 | C | Which part did the AI touch? | Catch changes made in the wrong part (a database call or a key in the frontend) | TC, cr×2, stb×2, stb+ex×1, TC, ptf×2, mc×1 | stb+ex (fallback: pick the reason from 3) | `wrong-layer*`, `exposed-secret` | MDN: Client-server overview |
| u02-l06 | F | Point the fix at the right part | Diagnose which part broke from the symptom, then pick the follow-up that names it | TC, mc×3, TC, stb×2, pbp×2, tib×1 | tib (fallback: pick the best explanation from 4) | fixing the screen when the data was never saved | MDN: How the web works |

**Checkpoint u02-cp:** 12 items: srt×3, ord×2, mc×3, ptf×1, pbp×1, stb×1, cr×1. Pass at 80% (10 of 12).

**Quick check pool:** 10 items: srt×3 (l01, l02, l03), ord×2 (l03), mc×3 (l02, l05, l06), ptf×1 (l01), pbp×1 (l04).

**Boss u02-boss: Map the AI's to-do app.** The AI built a small to-do app. No live AI (the steps are about the app's parts, not a page), so this boss costs 0 Sparks.
1. `srt`: sort the AI's pieces into frontend, backend, and database.
2. `ord`: trace what happens when you add a to-do.
3. `mc`: diagnose "the new to-do disappears after a refresh" (it was never saved).
4. `pbp`: pick the follow-up that names the right part.
5. `cr`: review the AI's change (approve, or tap the line that still only keeps the to-do on the screen).

Verified by structural checks plus owner review for steps 1 to 4 and the Code Review checks for step 5. Free preview: step 1.

---

## u03: Telling the AI what to build

- **Goal:** After this unit you can turn a fuzzy idea into a short spec with constraints and an example, give the AI the right context, build in small steps, and read a test as a spec.
- **Prerequisites:** `u01`, `u02`. **Skippable by:** Shipper (quick check).
- **Examples:** plain-language prompts; results are small HTML and JavaScript pages.
- **Sources:** Anthropic prompt engineering docs and tutorial; DeepLearning.AI, ChatGPT Prompt Engineering for Developers; Coursera, Generative AI for Software Development; Microsoft Learn, GitHub Copilot prompt engineering; Willison.
- **AI angle:** "fix it" vs a targeted request. Small steps beat one giant prompt.
- **Tool family:** no variants.
- **Verification:** structural plus owner review for prompts and specs; tests in `po` items run in the Node sandbox.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u03-l01 | L | What a spec is | A spec says inputs, outputs, rules, and what "done" looks like | TC, mc×2, srt×2, TC, pbp×2, ord×1, mc×1 | none | "make it nice" is a spec | Anthropic prompt tutorial ch. 2 |
| u03-l02 | L | Constraints and examples | Constraints and one worked example remove guessing | TC, pbp×3, TC, mc×2, srt×1, pbp×2 | none | more words means a better prompt | Anthropic prompt tutorial ch. 7 (using examples) |
| u03-l03 | L | Give it context | Give the goal, the relevant file, and what you already tried; leave out the rest | TC, srt×2, mc×2, TC, pbp×2, ptf×1, mc×1 | none | pasting the whole project; giving no files at all | Microsoft Learn: Copilot prompt engineering |
| u03-l04 | D | Small steps | Split a feature into steps the AI can do and you can check one at a time | TC, ord×3, pbp×1, pd×1, TC, ord×1, mc×2 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | asking for the whole app at once | Willison: using LLMs to write code |
| u03-l05 | C | Did it do what you asked? | Check the result against each line of the spec, and read a test as a spec | TC, cr×3, stb×1, stb+ex×1, TC, po×2, ttl×1 | stb+ex (fallback: pick the reason from 3) | `ignored-requirement*`, `overcomplicated`, `hallucinated-api` | GitHub Docs: Review AI-generated code |
| u03-l06 | F | Iterate, don't restart | Ask for one targeted change instead of "fix it" or starting over | TC, pbp×3, stb×2, TC, pd×1, mc×1, tib×1 | pd (fallback: pick-from-3 prompts, pre-generated AI replies); tib (fallback: pick the best explanation from 4) | "fix it" prompts; regenerating everything | DeepLearning.AI: ChatGPT Prompt Engineering for Developers (iterative prompting) |

**Checkpoint u03-cp:** 13 items: pbp×4, mc×3, ord×2, srt×1, po×1, stb×1, cr×1. Pass at 80% (11 of 13).

**Quick check pool:** 10 items: pbp×4 (l02, l03, l04, l06), mc×3 (l01, l03, l05), ord×2 (l04), srt×1 (l01).

**Boss u03-boss: Habit tracker, one step at a time.** Four `bc` steps, each adds one requirement:
1. Add a habit by name (an empty name is rejected).
2. Mark a habit done today.
3. Show a count of habits done today.
4. A reset button that clears today only.

Each step's hidden tests include all earlier steps' tests, so a regression fails. Free preview: step 1.

---

## u04: Reading what the AI wrote

- **Goal:** After this unit you can find your way around a project, trace a value through a function the AI wrote, tell your own files from installed packages, and catch made-up packages and functions before you keep the code.
- **Prerequisites:** `u02`. **Skippable by:** Shipper (quick check).
- **Examples:** JavaScript, `package.json`, and project trees.
- **Sources:** MDN (JavaScript functions, modules); npm docs (`package.json`); CS50P week 0; freeCodeCamp JS (functions); DeepLearning.AI, Pair Programming with an LLM; USENIX Security 2025 package hallucination study.
- **AI angle:** understand what it wrote before you keep it. Made-up packages and functions.
- **Tool family:** Pick the File items marked [TF] (reading project files). See "Tool family variants".
- **Code X-ray:** used here for following data (open question 23).
- **Verification:** JavaScript runs in the Node sandbox; package names are checked against the pinned npm snapshot; project trees are structural plus owner review. Old Unit 1 items that still fit (`po` and `ttl` on JavaScript values, open question 27) move into `u04-l02`.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u04-l01 | L | Find your way around | A project is folders of files with jobs: pages, components, server code, settings | TC, ptf×3 [TF], TC, srt×2, mc×2, ptf×1 [TF] | none | every file matters equally; editing `node_modules` | MDN: JavaScript modules |
| u04-l02 | L | Functions: in and out | Parameters take values in, `return` hands one value back; trace a value through calls | TC, po×3, xr×1, TC, ttl×2, ord×1, fb×1, mc×1 | none | `console.log` returns the value; `scope-bug` | MDN: Functions |
| u04-l03 | L | Packages and imports | An import pulls in your own file or an installed package; `package.json` lists what is installed | TC, mc×2, srt×2, TC, ttl×2, ptf×1, fb×1 | none | packages are part of the language; installing means importing | npm docs: package.json |
| u04-l04 | D | Ask for a function, then read it | Prompt for a function, then skim it: name, inputs, return, edge cases | TC, pbp×3, pd×1, TC, mc×2, ttl×2 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | reading every line before the shape; `overcomplicated` | DeepLearning.AI: Pair Programming with an LLM |
| u04-l05 | C | Real or made up? | Check that a function or package exists before you keep the code | TC, stb×2, ttl×1, stb+ex×1, TC, cr×2, mc×2 | stb+ex (fallback: pick the reason from 3) | `hallucinated-api`, `hallucinated-package*`, `overcomplicated` | USENIX Security 2025: package hallucinations |
| u04-l06 | F | Keep it or send it back | Pick the right fix or follow-up, and point it at the right file | TC, stb×3, TC, pbp×2, ptf×1 [TF], mc×1, tib×1 | tib (fallback: pick the best explanation from 4) | `hallucinated-package*`, `scope-bug`, return vs log | MDN: return |

**Checkpoint u04-cp:** 13 items: po×2, ttl×2, ptf×2, srt×1, mc×2, fb×1, pbp×1, stb×1, cr×1. Pass at 80% (11 of 13). Checkpoint `ptf` items use a generic web project tree (no variants).

**Quick check pool:** 10 items: po×2 (l02), ttl×2 (l02, l04), ptf×2 (l01, l06), srt×1 (l03), mc×2 (l01, l05), fb×1 (l03).

**Boss u04-boss: Read the AI's recipe app.** The AI built a small recipe app. No live AI, 0 Sparks.
1. `ptf`: find the file where "show the cooking time" belongs.
2. `ttl`: in `package.json`, tap the dependency that does not exist.
3. `po`: predict what the AI's `totalTime(steps)` returns for an empty list.
4. `cr`: review the AI's change (approve, or tap the line with the made-up function).
5. `pbp`: pick the follow-up that asks for a real package or none.

Verified by the pinned npm snapshot (step 2), the Node sandbox (step 3), Code Review checks (step 4), and structural checks plus owner review (steps 1 and 5). Free preview: step 1.

---

## u05: Save points: Git

- **Goal:** After this unit you can commit before the AI changes things, read its diff, keep secrets out of the repo, undo what it broke, work on a branch, resolve a conflict, and review its pull request.
- **Prerequisites:** `u04`. **Skippable by:** Shipper (quick check).
- **Examples:** Git commands and terminal output; diffs show JavaScript.
- **Sources:** Pro Git book; Git reference docs (`git-status`, `git-diff`, `git-restore`, `git-revert`, `git-merge`); GitHub Docs (pull requests, ignoring files); MIT Missing Semester (version control); The Odin Project (Git basics); Anthropic Academy, Claude Code in Action; GitHub Docs, "Review AI-generated code".
- **AI angle:** commit before the AI changes things, read its diff, undo what it broke, never commit secrets.
- **Tool family:** teach cards marked [TF] show the builder's version history and GitHub sync (app builder) or the terminal (editor and terminal) next to the same Git idea. Every graded item is the same for everyone.
- **Verification:** every terminal output shown is real output from running `git` in the pipeline sandbox. Repo states are scripted snapshots. `.gitignore` answers are checked with `git check-ignore`.

Follows the Unit 5 outline in `04-curriculum.md`.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u05-l01 | L | Save points | A repo stores history; a commit is a save point; commit before the AI changes things | TC [TF], mc×3, TC [TF], ord×2, srt×2, pbp×1 | none | Git is a backup service; commits save automatically | Pro Git 1.3: What is Git? |
| u05-l02 | L | status, add, commit | The everyday loop: change, stage, commit | TC [TF], po×3, TC, ord×2, srt×2, mc×1 | none | `git add` saves the change; staged vs unstaged | Pro Git 2.2: Recording changes |
| u05-l03 | C | Reading a diff | Read `+` and `-` lines to see what the AI actually changed | TC, ttl×3, po×1, TC, cr×3, stb+ex×1 | stb+ex (fallback: pick the reason from 3) | unrelated changes slipped into a diff; `overcomplicated` | Git docs: git-diff |
| u05-l04 | C | `.gitignore` and secrets | Keep `.env`, keys, and junk out of commits | TC, stb×3, srt×2, TC, mc×2, ttl×1 | none | `exposed-secret`; ignoring a file already tracked does nothing | GitHub Docs: Ignoring files |
| u05-l05 | F | Undo | `restore` throws away uncommitted edits; `revert` undoes a commit safely | TC [TF], mc×3, po×2, TC, ord×2, pbp×1 | none | `wrong-undo*` (rewriting shared history) | Git docs: git-restore, git-revert |
| u05-l06 | L | Branches | Try AI changes on a branch and keep `main` working | TC [TF], ord×2, po×3, TC, mc×2, pbp×1 | none | a branch is a copy of the folder | Pro Git 3.1: Branches in a nutshell |
| u05-l07 | F | Merging and conflicts | Read conflict markers and pick the right resolution | TC, ttl×3, TC, mc×3, stb×1, tib×1 | tib (fallback: pick the best explanation from 4) | `conflict-left*` (markers committed); keeping both sides blindly | Pro Git 3.2: Basic merge conflicts |
| u05-l08 | C | Pull requests and GitHub | Push a branch, open a PR, and review the AI's PR before merging | TC [TF], ord×2, TC, cr×3, pbp×2, mc×1 | none | merging without reading; `exposed-secret` in a PR | GitHub Docs: About pull requests |

**Checkpoint u05-cp:** 15 items: po×3, ord×3, mc×3, ttl×2, srt×1, stb×1, cr×2. Pass at 80% (12 of 15).

**Quick check pool:** 10 items: po×2 (l02, l06), ord×3 (l01, l05, l08), mc×3 (l04, l05, l07), ttl×1 (l03), srt×1 (l02).

**Boss u05-boss: Rescue the repo.** A mini repo where the AI made a mess. No live AI, 0 Sparks.
1. `ord`: commit the working state before letting the AI refactor.
2. `ttl`: read the AI's diff and tap the unrelated change it slipped in.
3. `stb`: find the committed `.env` and pick the fix (untrack it, add it to `.gitignore`, rotate the key).
4. `mc`: pick the right undo for a bad commit already pushed (`revert`, not a history rewrite).
5. `cr`: review the final PR, which still holds a merge conflict marker: pick the verdict **Bug** and tap the marker line.

Every diff and terminal output shown is real `git` output from the scripted repo snapshot. Steps 1, 3, and 4 have command answers: each is verified by running its commands on the snapshot in the sandbox and comparing the resulting tree and log with the expected state. Step 2's answer is the line the snapshot's unrelated change adds to the diff (Tap the Line checks). Step 5 uses the Code Review checks (a verdict plus a problem line), and the answer line is checked to hold a conflict marker. Free preview: step 1.

---

## u06: The UI

- **Goal:** After this unit you can name the components of a screen, tell why a layout breaks on a small screen, follow state through a form, and catch a form with missing labels.
- **Prerequisites:** `u02`, `u04`. **Skippable by:** Shipper (quick check).
- **Examples:** HTML, CSS, and JavaScript.
- **Sources:** MDN (HTML, CSS layout, forms); WCAG 2.2; The Odin Project (HTML and CSS); Full Stack Open part 1 (components and state).
- **AI angle:** UIs that look right but break on small screens, lose state, or skip labels.
- **Tool family:** no variants.
- **Verification:** JavaScript runs in the Node sandbox; HTML is checked with axe-core in Playwright; layout `stb` items are checked at a 320 px wide viewport in Playwright (no sideways overflow on the fixed page, overflow on the buggy page).

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u06-l01 | L | Components | A screen is built from reusable components | TC, srt×2, ptf×1, TC, mc×2, ttl×2, ord×1 | none | a page is one big block; every button is written again | Full Stack Open part 1 |
| u06-l02 | L | Layout and small screens | Flexible layouts fit any width; fixed widths break on phones | TC, mc×3, ttl×2, TC, srt×2, mc×1 | none | `fixed-width-layout*`; "it looks fine on my laptop" | MDN: CSS layout |
| u06-l03 | L | State | State is what the screen remembers; when it resets, what you typed is gone | TC, po×3, TC, ord×2, mc×2, ttl×1 | none | `lost-state*`; the screen remembers on its own | Full Stack Open part 1 (state) |
| u06-l04 | D | Ask for a UI that works everywhere | Ask for small screens, labels, and error states up front | TC, pbp×3, pd×1, TC, pbp×2, mc×2 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | asking only for how it looks | MDN: Responsive design |
| u06-l05 | C | Looks right, breaks | Catch missing labels, missing alt text, fixed widths, and lost state | TC, stb×2, ttl×1, stb+ex×1, TC, cr×2, mc×2 | stb+ex (fallback: pick the reason from 3) | `a11y-missing-label`, `a11y-missing-alt`, `fixed-width-layout*`, `lost-state*` | WCAG 2.2: Labels or Instructions |
| u06-l06 | F | Fix the form | Pick the fix or follow-up that makes a form usable for everyone | TC, stb×3, pbp×2, TC, mc×2, tib×1 | tib (fallback: pick the best explanation from 4) | `a11y-missing-label`, `missing-edge-case` | MDN: Web forms |

**Checkpoint u06-cp:** 13 items: srt×2, mc×3, ttl×2, po×2, ord×1, pbp×1, stb×1, cr×1. Pass at 80% (11 of 13).

**Quick check pool:** 10 items: srt×2 (l01, l02), mc×2 (l05, l06), ttl×2 (l01, l02), po×2 (l03), ord×1 (l03), pbp×1 (l04).

**Boss u06-boss: Signup form.**
1. `bc`: a signup form where every input has a label (axe rule `label`).
2. `bc`: show an error when the email is empty, and keep what the learner typed in the other fields.
3. `bc`: the form fits a 320 px wide screen with no sideways scrolling.
4. `stb`: find the edge case the AI's validation still misses.

Verified by hidden DOM tests, the axe subset, a viewport width check in the test script, and the Spot the Bug checks. Free preview: step 1.

---

## u07: How apps talk

- **Goal:** After this unit you can follow a request and its response, read status codes and JSON, and catch data that shows up empty because of a missing `await` or an unhandled error.
- **Prerequisites:** `u02`, `u04`. **Skippable by:** Shipper (quick check).
- **Examples:** JavaScript (`fetch`, `async`, `await`) and JSON.
- **Sources:** MDN (HTTP overview, status codes, Fetch API, JSON, `async function`); RFC 9110; CS50x week 8; Full Stack Open part 2; freeCodeCamp (asynchronous JavaScript); Willison (training cut-offs, outdated APIs).
- **AI angle:** why your data shows up empty (missing `await`, unhandled errors), invented API endpoints.
- **Tool family:** no variants.
- **Verification:** JavaScript runs in Node with a stubbed `fetch`. Build Challenge pages have no network: the hidden test script stubs `fetch` with fixed responses (success, slow, 404, 500).

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u07-l01 | L | Requests and responses | A request has a method, a URL, and maybe a body; the response has a status and a body | TC, ord×3, mc×2, TC, srt×2, ttl×1 | none | the page and the API are the same thing | MDN: An overview of HTTP |
| u07-l02 | L | Status codes and JSON | Read 2xx, 4xx, and 5xx codes and a JSON body | TC, mc×3, srt×1, TC, po×2, fb×1, ttl×1 | none | 200 means the data is right; 404 vs 500 | MDN: HTTP response status codes |
| u07-l03 | L | Waiting for data | `await` waits for the response; code after it runs later | TC, po×3, TC, ord×2, fb×2, stb×1 | none | `missing-await`; code runs in the order written | MDN: async function |
| u07-l04 | D | Ask the AI to fetch data | Tell the AI the endpoint, the response shape, the loading state, and the error case | TC, pbp×3, pd×1, TC, mc×2, pbp×2 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | forgetting the error case in the prompt | MDN: Using the Fetch API |
| u07-l05 | C | Why is my data empty? | Catch missing `await`, unchecked `response.ok`, invented endpoints, and old patterns | TC, stb×2, ttl×1, stb+ex×1, TC, cr×2, mc×2 | stb+ex (fallback: pick the reason from 3) | `missing-await`, `unhandled-promise`, `hallucinated-api`, `outdated-api*` | MDN: Response.ok |
| u07-l06 | F | Handle loading and errors | Diagnose the empty screen, then pick the fix or follow-up | TC, stb×3, mc×2, TC, pbp×2, tib×1 | tib (fallback: pick the best explanation from 4) | `missing-await`, `unhandled-promise` | MDN: Promise.prototype.catch() |

**Checkpoint u07-cp:** 13 items: ord×2, mc×3, po×2, srt×1, fb×1, ttl×1, pbp×1, stb×1, cr×1. Pass at 80% (11 of 13).

**Quick check pool:** 10 items: ord×2 (l01, l03), mc×3 (l02, l05, l06), po×2 (l02, l03), srt×1 (l01), fb×1 (l03), pbp×1 (l04).

**Boss u07-boss: Quote of the day card.**
1. `bc`: show the quote from the (stubbed) API.
2. `bc`: show a loading state while waiting (the stub delays the response).
3. `bc`: show a friendly error on a 500 response instead of a blank card.
4. `bc`: a retry button that loads again.

Verified by hidden tests that swap the `fetch` stub per scenario. Free preview: step 1.

---

## u08: Servers and backends

- **Goal:** After this unit you can say what a server does, read a route, tell where a piece of code runs (device, server, serverless function), and move logic the AI put in the frontend to the server.
- **Prerequisites:** `u07`. **Skippable by:** Shipper (quick check).
- **Examples:** JavaScript route handlers (Node style and Edge Function style) and project trees.
- **Sources:** MDN (server-side website programming); Supabase Edge Functions docs; Full Stack Open part 3.
- **AI angle:** logic the AI put in the frontend that belongs on the server.
- **Tool family:** no variants.
- **Verification:** route handlers run in Node in the sandbox and are called with scripted test requests; trees and sorting are structural plus owner review.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u08-l01 | L | What a server is | A server is a computer that waits for requests and answers them | TC, mc×3, srt×2, TC, ord×2, mc×1 | none | a server is a website; the server runs on your phone | MDN: Introduction to the server side |
| u08-l02 | L | Routes | A route matches a method and a path and runs one handler | TC, mc×2, po×3, TC, ttl×2, fb×1 | none | one route handles every request | MDN: Express routes |
| u08-l03 | L | Serverless and hosting | A serverless function runs only when called; static hosting serves files only | TC, mc×3, ptf×2, TC, srt×2, ord×1 | none | serverless means no server at all | Supabase docs: Edge Functions |
| u08-l04 | D | Tell the AI where code runs | Say which part runs on the server and what the frontend may see | TC, pbp×3, pd×1, TC, srt×1, pbp×2, mc×1 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | "add a discount" with no place named | MDN: Server-side web frameworks |
| u08-l05 | C | Logic in the wrong place | Catch prices, permissions, and keys the AI put in the frontend | TC, cr×2, stb×2, stb+ex×1, TC, srt×2, mc×1 | stb+ex (fallback: pick the reason from 3) | `trusting-client*`, `exposed-secret`, `wrong-layer*` | MDN: Website security |
| u08-l06 | F | Move it to the server | Pick the fix or follow-up that moves the logic, and the file it goes in | TC, stb×3, ptf×1, TC, pbp×2, mc×1, tib×1 | tib (fallback: pick the best explanation from 4) | `trusting-client*`, `wrong-layer*` | Full Stack Open part 3 |

**Checkpoint u08-cp:** 13 items: mc×3, srt×2, po×2, ttl×1, ptf×1, ord×1, pbp×1, stb×1, cr×1. Pass at 80% (11 of 13).

**Quick check pool:** 10 items: mc×3 (l01, l03, l06), srt×2 (l01, l05), po×2 (l02), ttl×1 (l02), ptf×1 (l03), pbp×1 (l04).

**Boss u08-boss: Move the price check.** The AI's shop page computes the discount in the browser. No live AI (servers don't run in a Build Challenge page), 0 Sparks.
1. `srt`: sort the shop's logic into browser and server.
2. `cr`: review the AI's page and tap the line that trusts the price from the browser.
3. `pbp`: pick the follow-up that moves the price check into a route.
4. `po`: predict the status code the AI's new route returns for a request with a made-up price.
5. `cr`: approve or reject the AI's final change.

Verified by running the route in Node with scripted requests (step 4), Code Review checks (steps 2 and 5), and structural checks plus owner review (steps 1 and 3). Free preview: step 1.

---

## u09: Databases

- **Goal:** After this unit you can read a table and a simple query, follow a relation between tables, explain what a migration is, and catch data the AI silently drops.
- **Prerequisites:** `u08`. **Skippable by:** none. Shipper start unit.
- **Examples:** SQL (run in SQLite) and plain language.
- **Sources:** PostgreSQL documentation; SQLite documentation; CS50x week 7 (SQL); Full Stack Open part 13.
- **AI angle:** missing migrations, wrong relations, data the AI silently drops.
- **Tool family:** no variants.
- **Verification:** every query and migration runs in SQLite in the sandbox; results and table shapes shown are real output.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u09-l01 | L | Tables, rows, and queries | A table stores rows; `SELECT ... WHERE` reads them | TC, po×3, srt×1, TC, fb×2, ttl×2 | none | a database is a big JSON file | SQLite docs: SELECT |
| u09-l02 | L | Relations | Tables point at each other with ids; a join reads both | TC, mc×2, po×2, TC, srt×2, ttl×1, fb×1 | none | copy the same data into every table | PostgreSQL docs: Joins between tables |
| u09-l03 | L | Migrations | A migration is a saved, ordered change to the database shape | TC, ord×3, mc×2, TC, po×2, ttl×1 | none | editing the live database by hand is fine; the app changes the database on its own | PostgreSQL docs: Modifying tables |
| u09-l04 | D | Ask for the right shape | Describe the data and how it relates; ask for a migration, not just code | TC, pbp×3, pd×1, TC, mc×2, pbp×2 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | "save the orders" with no shape | PostgreSQL docs: Data definition |
| u09-l05 | C | Data the AI drops | Catch missing migrations, wrong relations, and changes that lose data | TC, stb×2, ttl×1, stb+ex×1, TC, cr×2, po×2 | stb+ex (fallback: pick the reason from 3) | `missing-migration*`, `wrong-relation*`, `silent-data-loss*`, `missing-edge-case` | SQLite docs: ALTER TABLE |
| u09-l06 | F | Fix it with a migration | Pick the fix or follow-up that changes the shape safely | TC, stb×3, ord×1, TC, pbp×2, mc×1, tib×1 | tib (fallback: pick the best explanation from 4) | `missing-migration*`, `silent-data-loss*` | PostgreSQL docs: Modifying tables |

**Checkpoint u09-cp:** 14 items: po×3, fb×2, srt×2, ord×1, mc×2, ttl×1, pbp×1, stb×1, cr×1. Pass at 80% (12 of 14).

**Boss u09-boss: Notes app database.** No live AI, 0 Sparks.
1. `srt`: sort the notes app's data into the tables the AI should make.
2. `ord`: order the migration steps (write it, run it on a copy, check the data, run it for real).
3. `cr`: review the AI's migration and tap the line that drops the old notes.
4. `po`: predict what the query returns after the fixed migration.
5. `pbp`: pick the follow-up that asks for a migration that keeps the data.

Verified by running the migrations and queries in SQLite (steps 3 and 4) and structural checks plus owner review (steps 1, 2, and 5). Free preview: step 1.

---

## u10: Logins, secrets, security

- **Goal:** After this unit you can explain what a login and a session do, tell which checks must happen on the server, keep keys in environment variables, and catch injection, leaked keys, and risky packages.
- **Prerequisites:** `u08`, `u09`. **Skippable by:** none.
- **Examples:** JavaScript, HTML, SQL (SQLite), and `.env` files.
- **Sources:** OWASP Top 10; OWASP Cheat Sheet Series (Session Management, Secrets Management, SQL Injection Prevention, Cross Site Scripting Prevention); OWASP Top 10 for LLM Applications; CS50x weeks 7 and 9; Full Stack Open part 4; Veracode 2025 GenAI code security report and GitGuardian 2025 secrets report (vendor studies: cite as "one study found").
- **AI angle:** insecure defaults, leaked keys, trusting the client, fake packages.
- **Tool family:** no variants.
- **Verification:** JavaScript runs in the Node sandbox; SQL injection items run in SQLite (the injected text must change the result of the string-built query and not of the parameterized one); secret-like strings are checked by pattern (always obvious fakes like `sk_test_FAKE123`); package names use the pinned npm snapshot; row-level security uses `mc`, `srt`, and `ttl` only.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u10-l01 | L | Logins and sessions | The server checks the password; a session or token says who you are on later requests | TC, ord×3, mc×2, TC, srt×2, ttl×1 | none | the browser decides who is logged in | OWASP: Session Management Cheat Sheet |
| u10-l02 | L | Who can see what | Every request checks permissions on the server; row-level security does it in the database | TC, mc×3, srt×2, TC, ttl×2, ord×1 | none | `missing-auth-check*`; hiding a button is security | OWASP Top 10: A01 Broken Access Control |
| u10-l03 | L | Keys and environment variables | Keys live on the server in environment variables, never in frontend code or the repo | TC, srt×3, mc×2, TC, ptf×1, stb×2 | none | `exposed-secret`; a variable in frontend code is private | OWASP: Secrets Management Cheat Sheet |
| u10-l04 | C | Never trust input | Text glued into a query or into HTML can change what runs | TC, po×2 (SQL), TC, stb×3, stb+ex×1, mc×1, ttl×1 | stb+ex (fallback: pick the reason from 3) | `injection`, `unvalidated-input` | OWASP: SQL Injection Prevention Cheat Sheet |
| u10-l05 | D | Ask for safe defaults | Ask for server-side checks, parameterized queries, and real, maintained packages | TC, pbp×3, pd×1, TC, mc×2, pbp×2 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | "make a login" with no rules; "add a package for that" | OWASP Top 10 for LLM Applications |
| u10-l06 | F | Fix it safely | Review the AI's insecure code, then pick the fix or follow-up | TC, stb×3, cr×2, TC, pbp×1, mc×1, tib×1 | tib (fallback: pick the best explanation from 4) | `trusting-client*`, `hallucinated-package*`, `injection`, `exposed-secret` | OWASP Top 10: A03 Injection |

**Checkpoint u10-cp:** 14 items: srt×2, mc×3, ord×1, ttl×2, po×2 (SQL), ptf×1, pbp×1, stb×1, cr×1. Pass at 80% (12 of 14).

**Boss u10-boss: Private notes page.**
1. `bc`: a notes page that shows notes safely (the test adds a note containing `<img src=x onerror=...>` and checks no element is created).
2. `bc`: a login form with labeled inputs and a clear error message (axe `label`), with no secret-like strings anywhere in the page.
3. `cr`: review the AI's server query (string-built SQL) and tap the line.
4. `mc`: pick the parameterized version of the query.

Verified by hidden DOM tests, the secret-pattern quality check, the axe subset, and SQLite runs in the pipeline (steps 3 and 4). Free preview: step 1.

---

## u11: When it breaks

- **Goal:** After this unit you can read an error message and a stack trace, use logs, reproduce a bug, describe it so the AI fixes the right thing, and prove the fix with a test.
- **Prerequisites:** `u03`, `u04`, `u07`. **Skippable by:** none.
- **Examples:** JavaScript; one Python script example where a traceback is the natural example.
- **Sources:** MDN (JavaScript errors, console); MIT Missing Semester (debugging); The Odin Project (understanding errors); CS50P weeks 3 (exceptions) and 5 (unit tests); DeepLearning.AI, Pair Programming with an LLM (debugging).
- **AI angle:** describe the bug so the AI fixes the right thing, not "it doesn't work".
- **Tool family:** no variants.
- **Verification:** error messages, stack traces, logs, and test results shown are real output from running the code in the sandbox (Node, and Python for the one script example).

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u11-l01 | L | Read the error | An error names a type, a message, and a line | TC, mc×3, TC, ttl×2, po×3 | none | errors are noise to skip; `TypeError` vs `ReferenceError` | MDN: JavaScript error reference |
| u11-l02 | L | Stack traces and logs | A stack trace lists the calls that led to the error; logs show what was really there | TC, ttl×3, TC, ord×2, mc×2, po×1 (Py) | none | the top line is always the cause; logging the wrong value | MIT Missing Semester: Debugging and profiling |
| u11-l03 | L | Reproduce it | Write the exact steps that make the bug happen, every time | TC, ord×3, mc×2, TC, srt×2, po×1 | none | "it works on my machine"; "it breaks sometimes" | The Odin Project: Understanding errors |
| u11-l04 | D | Describe the bug | A bug report for the AI has the error, the steps, what you expected, and what happened | TC, pbp×3, pd×1, TC, mc×2, pbp×2 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | "fix it" prompts; pasting only the error | DeepLearning.AI: Pair Programming with an LLM |
| u11-l05 | C | Fixes that hide the bug | Catch AI fixes that swallow errors or invent functions | TC, po×2, TC, stb×2, stb+ex×1, cr×2, ttl×1 | stb+ex (fallback: pick the reason from 3) | `swallowed-error*`, `hallucinated-api`, `scope-bug` | MDN: try...catch |
| u11-l06 | F | Prove the fix | A test that fails before the fix and passes after it proves the fix | TC, po×3, cr×2, TC, stb×1, pbp×1, tib×1 | tib (fallback: pick the best explanation from 4) | `skipped-test*`, `weak-assertion*`, changed expected value | CS50P week 5: Unit tests |

**Checkpoint u11-cp:** 13 items: mc×3, ttl×3, po×2, ord×1, srt×1, pbp×1, stb×1, cr×1. Pass at 80% (11 of 13).

**Boss u11-boss: Broken weather card.** Starts from a supplied page that throws. No live AI, 0 Sparks.
1. `mc`: what does this console error mean?
2. `ttl`: tap the frame in the stack trace that is the app's own code.
3. `pbp`: pick the bug report that gets the AI to fix the right thing.
4. `cr`: review the AI's patch (does it hide the error with an empty `catch`?).
5. `po`: predict the test result after the correct fix.

Verified by real console output and test runs in the Node sandbox (steps 1, 2, and 5), Code Review checks (step 4), and owner review (step 3). Free preview: step 1.

---

## u12: Shipping it

- **Goal:** After this unit you can explain what deploying does, keep dev, preview, and production apart, set environment variables in production, read a failed deploy, and avoid a surprise bill.
- **Prerequisites:** `u05`, `u08`, `u10`. **Skippable by:** none.
- **Examples:** shell commands, deploy logs, JavaScript config, and project trees.
- **Sources:** The Twelve-Factor App (config, dev/prod parity); MDN (HTTPS); GitHub Docs; MIT Missing Semester (packaging and shipping code); Full Stack Open part 11 (CI/CD).
- **AI angle:** "works on my machine", keys missing in production, surprise bills.
- **Tool family:** deploy steps and where variables are set are marked [TF]. See "Tool family variants".
- **Verification:** environment variable items run in the Node sandbox with and without the variable set; deploy logs shown are captured from scripted runs; steps and trees are structural plus owner review. Host and builder screens are described in plain words, with no brand names in graded items (`07-content-pipeline.md`).

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Targets | basedOn |
|---|---|---|---|---|---|---|---|
| u12-l01 | L | What deploying means | Deploying copies a version of your app to a computer that serves it to everyone | TC [TF], ord×3 [TF], mc×2, TC, srt×2, mc×1 | none | deploying is saving; the live app updates as you edit | MIT Missing Semester: Packaging and shipping code |
| u12-l02 | L | Dev, preview, production | Each environment has its own settings and its own data | TC, srt×3, mc×2, TC, ord×1, ttl×2 | none | testing on the live database; one set of keys for everything | The Twelve-Factor App: Dev/prod parity |
| u12-l03 | L | Variables, domains, HTTPS | Production needs its own environment variables; a domain points at the host; HTTPS is required | TC, mc×3, ptf×1 [TF], TC, stb×2, srt×2 | none | `missing-env-var*`; `.env` is uploaded with the app | The Twelve-Factor App: Config |
| u12-l04 | D | Get it ready to ship | Ask the AI for a deploy checklist, production settings, and spending limits | TC, pbp×3, pd×1, TC, mc×2, ord×1 [TF], srt×1 | pd (fallback: pick-from-3 prompts, pre-generated AI replies) | "deploy it" with no environment named | GitHub Docs: About continuous deployment |
| u12-l05 | C | Works on my machine | Catch keys missing in production, dev URLs left in, and code that runs up a bill | TC, stb×2, ttl×1, stb+ex×1, TC, cr×2, mc×1, pbp×1 | stb+ex (fallback: pick the reason from 3) | `missing-env-var*`, `exposed-secret`, `runaway-cost*` | The Twelve-Factor App: Config |
| u12-l06 | F | Fix the broken deploy | Read the deploy log, diagnose the cause, and pick the fix or follow-up | TC, mc×2, stb×2, TC, pbp×2, ptf×1 [TF], tib×1 | tib (fallback: pick the best explanation from 4) | `missing-env-var*`; the build fails on a missing package | Full Stack Open part 11 |

**Checkpoint u12-cp:** 13 items: srt×3, mc×3, ord×1, ttl×2, ptf×1, pbp×1, stb×1, cr×1. Pass at 80% (11 of 13). Tool-neutral: deploy steps are described in plain words that fit any host.

**Boss u12-boss: Ship the quote card.** The learner takes the `u07` quote card to production. No live AI, 0 Sparks.
1. `ord`: order the steps from a commit to a live page.
2. `srt`: sort the variables into dev, preview, and production.
3. `mc`: diagnose "the live card says `undefined` but it works on my machine".
4. `stb`: find the line that reads a key the production environment never had, and pick the fix.
5. `cr`: approve or reject the AI's final change before it goes to production.

Verified by the Node sandbox with and without the variable set (steps 3 and 4), Code Review checks (step 5), and structural checks plus owner review (steps 1 and 2). Free preview: step 1.

---

## Totals

Graded counts exclude teach cards and Code X-ray. Live Sparks assume one attempt per live exercise. Boss Sparks assume one attempt per `bc` step (3 each). Quick check pools reuse checkpoint items, so they add no new items.

| Unit | Lessons | Graded in lessons | Teach cards | Checkpoint | Quick check pool | Boss steps | Graded total | Live AI in lessons | Sparks, lessons (live) | Sparks, boss (live) |
|---|---|---|---|---|---|---|---|---|---|---|
| u01 | 6 | 48 | 12 | 13 | 10 | 4 | 65 | 3 (pd, stb+ex, tib) | 3 | 6 |
| u02 | 6 | 48 | 12 | 12 | 10 | 5 | 65 | 3 (pd, stb+ex, tib) | 3 | 0 |
| u03 | 6 | 48 | 12 | 13 | 10 | 4 | 65 | 4 (pd×2, stb+ex, tib) | 4 | 12 |
| u04 | 6 | 48 | 12 | 13 | 10 | 5 | 66 | 3 (pd, stb+ex, tib) | 3 | 0 |
| u05 | 8 | 64 | 16 | 15 | 10 | 5 | 84 | 2 (stb+ex, tib) | 2 | 0 |
| u06 | 6 | 48 | 12 | 13 | 10 | 4 | 65 | 3 (pd, stb+ex, tib) | 3 | 9 |
| u07 | 6 | 48 | 12 | 13 | 10 | 4 | 65 | 3 (pd, stb+ex, tib) | 3 | 12 |
| u08 | 6 | 48 | 12 | 13 | 10 | 5 | 66 | 3 (pd, stb+ex, tib) | 3 | 0 |
| u09 | 6 | 48 | 12 | 14 | none | 5 | 67 | 3 (pd, stb+ex, tib) | 3 | 0 |
| u10 | 6 | 48 | 12 | 14 | none | 4 | 66 | 3 (pd, stb+ex, tib) | 3 | 6 |
| u11 | 6 | 48 | 12 | 13 | none | 5 | 66 | 3 (pd, stb+ex, tib) | 3 | 0 |
| u12 | 6 | 48 | 12 | 13 | none | 5 | 66 | 3 (pd, stb+ex, tib) | 3 | 0 |
| **Total** | **74** | **592** | **148** | **159** | **80** | **55** | **806** | **36** | **36** | **45** |

Notes:
- **74 lessons:** 11 units of 6 plus Git with 8, matching `04-curriculum.md`. Every lesson has 8 graded items and 2 teach cards (10 screens; `u04-l02` adds one Code X-ray, 11 screens).
- **[TF] items** add authoring work, not graded slots. Each needs a second item: `u04` has 5 (Pick the File), `u05` has 6 (teach cards), `u12` has 7 (1 teach card, 4 Order the Steps, 2 Pick the File).
- The Sparks columns count live calls only. Free learners also spend 1 Spark per pool item (`stb`, `cr`); an `stb+ex` item is a pool item plus the live Explain step, so it costs a free learner 2. With pool items, a lesson costs a free learner 0 to 2 Sparks for `L` and `D` lessons, at most 4 for `F` lessons (`u10-l06` costs 6 and follows a `D` lesson that costs 1), and at most 6 for `C` lessons. Any two lessons in a row therefore cost at most 10 Sparks, so the 10 free Sparks a day always cover 2 full lessons, matching the decision in `00-decisions.md`. A whole unit's lessons cost a free learner 10 to 14 Sparks. A checkpoint adds at most 2 (3 for `u05`); the lesson before it is an `F` lesson (at most 4, or 6 for `u10-l06`) or, in `u05`, a `C` lesson that costs 3, so a last lesson plus its checkpoint costs at most 8.
- Boss levels with no live AI (0 Sparks): `u02`, `u04`, `u05`, `u08`, `u09`, `u11`, `u12`.
- Pools are sized from these counts (3 times the slots, never below the `07-content-pipeline.md` targets), so the generated item count is well above the 806 graded slots.

## Content production order

The order follows the three start units (Starter `u01`, Builder `u02`, Shipper `u09`) and the tooling each unit needs.

1. **`u01`** first: it is the vertical slice (teach cards, Sort It, Prompt Duel, Explain, Teach It Back, the checkpoint with its quick check pool, and a Build Challenge boss). The old Unit 1 items in the bundled pack move to `u04-l02` (open question 27).
2. **`u02`**: the Builder start unit, and the first unit built mostly on Sort It, Pick the File, and trace the request. Proves the concept types end to end.
3. **`u03`, `u04`**: prompts and reading code. `u04` needs Code X-ray, the pinned npm snapshot, and the first [TF] variants.
4. **Checkpoints of `u05` to `u08`, then `u09`**: Shippers start at `u09` and need a quick check for every unit from `u01` to `u08`. The quick check pools live in the checkpoints, so those checkpoints are authored before the rest of `u05` to `u08`. `u09` needs the SQLite runner.
5. **`u05` (Git)**: needs the scripted repo snapshots and the `git` sandbox runner, plus [TF] teach cards.
6. **`u06`, `u07`**: Build Challenge bosses with the axe subset, the viewport width check, and the `fetch` stub.
7. **`u08`**: needs the Node route runner with scripted requests.
8. **`u10`**: security checks (secret patterns, injection runs in SQLite) and the most review time.
9. **`u11`**: needs real error and test output from the sandbox (Node and one Python script).
10. **`u12`** last: environment variable runs, captured deploy logs, and [TF] deploy variants.

## Assumptions and open questions

Decided here to keep moving (simplest option). Each needs the owner's confirmation and should be added to `00-decisions.md`.

1. **74 lessons, 8 graded items and 2 teach cards each.** Every lesson has exactly 8 graded items (the low end of 8 to 15) so lessons stay near 5 minutes. Checkpoints have 12 to 15 items and pass at 80%, rounded up (10 of 12, 11 of 13, 12 of 14, 12 of 15).
2. **Step letters and names.** `L` maps to `learnByHand` and `F` to `fixByHand` until open question 28 renames them to `learnIdea` and `fixWithAI`. Git (`u05`) has no `D` lesson, since Git has nothing for the AI to build; its lessons still use `pbp` for prompts.
3. **Live type placement (open question 32).** `stb+ex` sits in `C` lessons and `tib` in `F` lessons. Build Challenge appears only in boss levels.
4. **Tool family variants.** [TF] items are two separate items with the same goal; the lesson ref names both. Proposed lesson ref shape (needs `12-data-models.md`): the ref keeps its normal `kind` and replaces `id` with `variants`. A graded item: `{ "kind": "static", "variants": { "appBuilder": "ptf_u04_0001", "editorTerminal": "ptf_u04_0002" } }`. A teach card (all 6 in `u05` and 1 in `u12-l01`): `{ "kind": "teachCard", "variants": { "appBuilder": "tc_u05_0001", "editorTerminal": "tc_u05_0002" } }`. Only `static` and `teachCard` refs take `variants`; [TF] items are never pool or live refs. Learners with no tool family get the app builder variant. In `u05` only teach cards vary. Checkpoints, quick checks, and boss levels never vary.
5. **Quick check pools.** 10 items per skippable unit (`u01` to `u08`), taken from the checkpoint and flagged `quickCheck: true` (needs `12-data-models.md`), covering every lesson's idea, and limited to types that never cost Sparks (no `stb`, `cr`, or live AI). The app draws 5 at random; a retake draws again.
6. **New bug tags:** `wrong-layer`, `ignored-requirement`, `hallucinated-package`, `wrong-undo`, `conflict-left`, `fixed-width-layout`, `lost-state`, `outdated-api`, `trusting-client`, `missing-auth-check`, `missing-migration`, `wrong-relation`, `silent-data-loss`, `swallowed-error`, `skipped-test`, `weak-assertion`, `missing-env-var`, `runaway-cost`. They need adding to the taxonomy in `05-exercise-types.md`.
7. **New verification checks** for `07-content-pipeline.md`: `git check-ignore` for `.gitignore` items, a viewport width check for layout items, a Node route runner with scripted requests, SQLite runs for injection and migrations, environment variable runs with and without the variable, and captured deploy logs.
8. **Pool targets for Sort It and Pick the File** (open question 31): 3 times the slots in this plan, with no fixed per-unit minimum, since both are authored rather than generated. `07-content-pipeline.md` should record that.
9. **Boss levels.** Seven bosses (`u02`, `u04`, `u05`, `u08`, `u09`, `u11`, `u12`) have no live AI and cost 0 Sparks, because their ideas (parts of an app, reading code, Git, servers, databases, debugging, deploying) do not fit a single-page Build Challenge. Every step must pass. Free preview is step 1 (`19-screens.md` S33 assumes step 1 is usually a Build Challenge; for these bosses it is a static step with normal heart rules).
10. **No Build Challenge fix mode.** The old plan's debugging boss needed one; the new `u11` boss reviews the AI's patch instead, so `05-exercise-types.md` needs no change.
11. **Row-level security** is taught with `mc`, `srt`, and `ttl` only, so the sandbox needs SQLite but not Postgres.
12. **Real package names** (`u04`, `u10`) are allowed in examples even though the pipeline bans brand names, because the lesson is about real registries. Host and builder names never appear in graded items (`u12`).
13. **Old Unit 1 content** (open question 27) moves to `u04-l02`, which uses `po` and `ttl` on JavaScript functions and values.
14. **Free Spark cost per lesson.** To keep the "about 2 full lessons a day" decision, a lesson costs a free learner at most 6 Sparks (pool items plus live items, with `stb+ex` counted as 2), and any two lessons in a row cost at most 10. `C` lessons therefore hold at most 4 pool items next to their `stb+ex`, with Tap the Line or Multiple Choice filling the other slots.
15. **Pool items in checkpoints.** A skipped pool item counts as wrong. Each checkpoint holds at most as many pool items (`stb`, `cr`) as it can miss and still pass at 80% (2 in 12 to 14 items, 3 in `u05`'s 15), so a free learner out of Sparks can still pass, and the checkpoint costs a free learner at most 2 Sparks (3 for `u05`). Alternatives: leave skipped items out of the score, or make pool items free inside checkpoints (a monetization change).
16. **Spot the Bug Explain ref.** `stb+ex` is a `spotTheBug` pool ref with a new field, `explain: true` (needs `12-data-models.md`): `{ "kind": "pool", "pool": "spotTheBug", "concept": "await", "difficulty": 2, "explain": true }`. The app draws a normal Spot the Bug item, then adds the live Explain step graded against that item's stored `explanation`. Every other live ref carries a `fallbackId`, but a pool ref cannot: the item is drawn at play time, so a fixed fallback would not match its bug. Instead, the fallback travels with the item: an `explain: true` ref only draws Spot the Bug items that carry a proposed `explainChoices` field (3 reasons, one marked correct, matching the stored `explanation`), and the app shows them as "pick the reason from 3" when the learner is out of Sparks or hits the daily AI cap. The pipeline checks that each lesson's `explain: true` pool has enough such items. Confirm or change (for example, a separate `live` ref type for Explain).
