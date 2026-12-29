# Exercise types

> Updated 2026-12-17 for the pivot to teaching AI prompting and use. Prompting answers can't be checked by running code, so every type now states exactly how it is graded and how its key is verified before publishing. See "Grading tiers" first.

Every exercise is one screen, one task. Exercise data is structured JSON (schemas in `12-data-models.md`, which still needs the new payloads). **The app checks answers itself** from the data, except where a type explicitly allows rubric grading.

## Grading tiers

Every graded type uses one of three tiers. A live AI response never decides alone whether a learner is right.

| Tier | What decides "correct" | Used by | Can cost a heart? |
|---|---|---|---|
| **A. Fixed key** | The learner's choice is compared to a stored key (option, span, group, sequence, chip set). The key is verified in the pipeline before publishing. | Most types | Yes |
| **B. Fixed checks on live output** | A live model answers the learner's prompt. Deterministic checks stored with the exercise (word count, bullet count, required facts present, valid JSON, forbidden content absent) score that answer. The AI produces the thing being checked; it does not grade it. | Prompt Duel | No |
| **C. Fixed rubric** | A model compares the learner's text to a stored reference answer and rubric (key ideas required, misconceptions to flag) with forced structured output. The model only marks each stored key idea present or missing and lists stated misconceptions; pass, partial, or fail is computed from those marks in code. (The cheapest current Haiku rejects non-default temperature, so consistency comes from the fixed rubric and per-item checks, not temperature 0.) | Teach It Back, Explain steps, Prompt Duel prompt score | No |

Rules for tier C:
- The rubric and reference answer are authored, reviewed, and stored with the exercise. The live model never invents the criteria.
- The learner can tap "I think this was graded wrong". Flags go to the review tool and feed rubric fixes.
- Tier B and C results give XP but never remove a heart, because live output can vary (decided 2026-12-17).

## How keys are verified (pipeline)

Code execution still verifies the AI for Coding track. Prompting content uses three new verification methods (to be specified in `07-content-pipeline.md`):

1. **Source in the exercise.** For hallucination items, the exercise contains its own source (an article excerpt, a table, an email, a policy). Every claim in the AI's answer is tagged `supported` or `unsupported` with a pointer to the source line. The key is checkable by the learner and the reviewer without outside knowledge.
2. **Recorded runs.** For anything that depends on model behavior, the pipeline sends the prompt to a fixed set of pinned models, several times each (2 pinned models, 5 runs each, default temperature). Outputs are stored. Fixed checks (the same kind as tier B) score each output. The key must win by a clear margin (thresholds per type below). Responses shown to learners are real recorded outputs, lightly trimmed, never invented.
3. **Cited fact.** Facts about models, privacy, or cost are tied to a cited source (provider docs, OWASP, NIST, a published case). Token counts are produced by running the real tokenizer.

Every exercise also passes 100% owner review in the review tool.

## Summary

| Type | Source | Live AI? | Spark cost | Tier | Key verified by |
|---|---|---|---|---|---|
| Teach Card | authored | No | 0 | Not graded | Owner review |
| Multiple Choice | authored | No | 0 | A | Cited fact |
| Order the Steps | authored | No | 0 | A | Cited fact |
| Fill the Blank | authored | No | 0 | A | Cited fact or recorded runs |
| Tap the Part | authored / pool | No | 0 | A | Source in exercise or cited fact |
| System Design | authored | No | 0 | A | Cited fact |
| Pack the Context | authored | No | 0 | A | Cited fact |
| Drive the Agent | authored | No | 0 | A | Cited fact |
| Run the Query | authored | No | 0 | A | Every combination run on a real database |
| Pick the Better Prompt | authored / pool | No | 0 | A | Recorded runs |
| Build the Prompt | authored | No | 0 | A | Recorded runs |
| Predict What the AI Will Say | generated pool | No | 0 | A | Recorded runs |
| Spot the Hallucination | generated pool | No | Pool rules (see Sparks) | A | Source in exercise |
| Spot the Hallucination: Explain | live | Yes | 1 | C | Stored explanation and rubric |
| Prompt Duel | live | Yes | 1 | B (+ C for prompt score) | Requirement checks verified against reference prompts |
| Teach It Back | live | Yes | 1 | C | Stored reference and rubric |
| Spot the Bug (AI for Coding) | generated pool | No | Pool rules | A | Code execution (unchanged) |
| Code Review (AI for Coding) | generated pool | No | Pool rules | A | Code execution (unchanged) |
| Predict the Output (AI for Coding) | authored / pool | No | 0 | A | Code execution (unchanged) |

Every live type ships with a pre-generated fallback (see `06-ai-system.md`). Checkpoints never use live AI.

**Moved to Later** (decided 2026-12-17): Hand Fix and the code keyboard, Code X-ray, Build Challenge. They only served the coding tracks, which are now one track.

## Teach Card
Comes before each new idea, and opens every lesson: nothing is asked before it is taught (changed 2026-12-21 at Aydin's request). 2 to 3 short sentences, an optional tiny example (a short prompt or response, max 6 lines), an optional glossary term.

A card can carry a **worked example** of 1 to 5 steps. Each tap of Next shows a page with its own short title, a sentence or two, and one picture (see Pictures below). (Page titles: Aydin, 2026-12-29.) A step without a picture keeps the one before it. Back goes back a step.

### Pictures
Added 2026-12-22 at Aydin's request: a drawing often explains an idea faster than a sentence, and real numbers make it easier to trust. Pictures are data in the content files and the app draws them, so they work in dark mode, at every text size, and with VoiceOver. No image files.

| Picture | Use it for |
|---|---|
| `code` | Lines of code, with the ones that matter marked |
| `table` | Rows of data, or a comparison of a few options |
| `flow` | 2 to 6 steps in order, one marked. `loop` when the last step leads back to the first: it is drawn as a ring |
| `note` | Text someone writes, such as a prompt or a memory file |
| `diagram` | A node graph: parts of a system, a tree, linked tables, branches in Git |
| `sequence` | Who says what to whom, in order: a request and its response, a login, two agents, two users writing at once |
| `scene` | A story with real things in it: a browser with the page the visitor sees, a server with the list it looks in, a database with its rows, and what moves between them. Several steps show the same scene, changed a little each time |
| `map` | Where things are in the world, and how far apart. The app works out the distance |
| `chart` | Numbers: `bar` to compare, `line` for growth, `parts` for how a whole splits up |

- **Pick the picture by the idea.** If the text says "sends", "answers", or "at the same time", it is a sequence. If it says "is connected to" or "sits in front of", it is a diagram. If it says "faster", "more", or "most of", it is a chart. If a picture only repeats the sentence, leave it out. Draw no arrow to a part that gets no traffic (a crashed server, a blocked folder), and mark a message that never arrives as `lost`.
- **Few words, no people's names.** (Aydin, 2026-12-22.) Leave out every label and caption that the drawing or the step's text already makes clear. Arrows and small details say what moves: "the page", "your orders", `GET /mugs`. A person's name appears only where the picture can't be read without it.
- **Show the thing, not its name.** A box that only says "Server" adds nothing to a sentence that says "server". Show the list it looks in and mark the row it finds. Use a `scene` for that.
- **Numbers say where they come from.** Every chart has a `basis`, and the app shows it under the chart: `source` (published numbers, with a link the pipeline checks), `calculated` (worked out from a rule, with the rule), or `example` (made up to show the idea). Never draw a made-up number as a measurement.
- **One idea is marked** per step (`active` or `highlight`). To explain a system part by part, repeat the same picture and move the mark. In a `scene`, keep the same parts in the same places.

No grading, hearts, or XP. Can be reopened from the result banner of the exercises that follow it.

## Hands-on types

Added 2026-12-21 at Aydin's request: lessons should be played, not read. Each one gives the learner something to operate and shows what their choice causes. All three are tier A: the key is fixed and stored, and what plays out on screen is authored, never live.

### System Design
One architecture diagram (3 to 9 boxes joined by arrows) with three ways to play it:
- **Build:** drag or tap parts (cache, queue, load balancer) into the empty slots, then tap "Run it". A request travels through the design stop by stop. With a wrong part, it stops there and says what goes wrong ("A queue is for work that can wait. The shopper is waiting now.").
- **Trace:** follow a request. It stands at the first box, and the learner taps where it goes next, one stop at a time. A right tap moves it there and shows what happens. A wrong tap shakes and says why, and they try again. A tap on the box where the request already is makes it bounce. There is no Check button. At the end, a stop missed on the first pick is marked on the box where the request really went.
- **Find:** tap the box that answers the question: the bottleneck, the single point of failure, the box that leaks a secret.
- **Grading:** every slot holds an accepted part (build), the right first pick at every stop (trace), exact boxes (find). Each part exists once, and at least one is left over.
- **Accessibility:** everything works by tapping, dragging is optional. VoiceOver reads each box with what it connects to, and each stop of the run is announced. Rows stack at accessibility text sizes. With Reduce Motion the request jumps between boxes instead of gliding.

### Pack the Context
- A task, a budget, and 4 to 8 things that could go in (files, logs, notes, rules). A meter fills as the learner picks. Over budget, Check is off.
- In memory file mode the file starts full and the learner cuts lines.
- After checking, every item says why it helps or hurts.
- **Grading:** every `must` item in, no `cut` item in, within budget. `ok` items are fine either way.

### Drive the Agent
- A scripted coding session of 1 to 4 moves. The agent writes, edits, and runs commands; the learner picks what to say or do next.
- Every choice plays out. A bad move shows what it costs, then rewinds so the learner can try another.
- The agent's messages, commands and edits come in one after another (0.6 seconds apart), then the choices. A tap shows the rest at once. With Reduce Motion or VoiceOver it is all there from the start.
- It is labeled "Practice session", because the agent's lines are written by us, not recorded from a model.
- **Grading:** the best move at every step on the first try.
- **Verified by:** cited fact. The best move must follow from the cited guide, and claims about models stay out of the script.

### Run the Query
Added 2026-12-21 for the data units.
- One to three small tables, and a SQL query with 1 to 3 parts to choose. As soon as every part has a choice, the rows it returns appear below. Trying is free, only Check is graded.
- A combination that the database refuses shows the database's error.
- **Grading:** the right option in every part.
- **Verified by:** the pipeline runs every combination on SQLite, compares the stored rows, and fails the item if another combination returns the same rows as the answer. Items use only SQL that works the same way in PostgreSQL.

## Static types

### Multiple Choice (concept check)
- A plain-language question with 3 or 4 options. Use sparingly.
- Example: "Why might the AI give a different answer to the same question tomorrow?"
- **Grading:** option match. **Verified by:** cited fact.

### Order the Steps
- Put steps in order: a good research workflow, the steps to check a citation, the order to build up a long prompt.
- **Grading:** sequence match (accepted alternative orders listed). **Verified by:** cited fact.

### Fill the Blank
- A prompt with one or more blanks. The learner taps chips from a word bank ("in 3 bullets", "for a 10-year-old", "under 100 words").
- **Grading:** chip match, accepted variants listed. **Verified by:** cited fact, or recorded runs when the blank changes the output.

### Tap the Part (generalized from Tap the Line)
- Text (a prompt, an AI answer, a document) is split into tappable spans (sentences or phrases).
- "Tap the part of this prompt that leaks private data." "Tap the sentence that makes this prompt vague."
- Code snippets in AI for Coding use the same view with lines as spans.
- **Grading:** span id match (one or more correct spans). **Verified by:** source in exercise or cited fact.

### Pick the Better Prompt (kept)
- Two or three prompts for the same goal. The learner picks the one most likely to get the right result.
- **Follow-up mode** (new): a short chat where the AI's answer missed. The learner picks the best next message ("Shorter, and keep the second point" vs "Try again" vs starting a new chat).
- Explanation highlights what made it better (goal, context, constraints, example, format).
- **Grading:** option match.
- **Verified by recorded runs:** each option is run on the pinned models. Each output is scored by the exercise's fixed checks (for example: 3 bullets, under 60 words, mentions the deadline). The correct option must pass in at least 80% of runs and every other option in at most 40%. If not, the exercise is rejected or rewritten. The best recorded output of each option can be shown after answering ("Here is what each prompt actually got").

### Build the Prompt (new)
- Tap-first prompt writing. A goal card ("Get a polite reply to a client who is late paying"), and labeled slots: Goal, Audience, Context, Constraints, Format. The learner fills slots from chips, including distractor chips (vague, irrelevant, or unsafe ones such as pasting the client's bank details).
- Also the easy level of Prompt Duel.
- **Grading:** every required slot holds an accepted chip, and no "never" chip is used. Optional slots can be left empty.
- **Verified by recorded runs:** the assembled correct prompt passes the fixed checks in at least 80% of runs; a prompt built from the main distractor chips passes in at most 40%.

### Predict What the AI Will Say (new)
- Shows a prompt (and any context the AI sees). The learner picks what the AI will most likely do, from 3 or 4 options.
- Options describe behavior, not exact words: "Gives a confident answer with a made-up source", "Asks what format you want", "Ignores the 50-word limit", "Says it can't know today's date".
- After answering, the app shows a real recorded response.
- **Grading:** option match.
- **Verified by recorded runs:** the pipeline runs the prompt on the pinned models. A reviewer (helped by fixed checks where possible) labels each recorded output with the option it matches. The correct option must match at least 70% of runs on every pinned model, and each distractor at most 10%. Copy always says "most likely".
- Each item stores the models and date it was verified on, and is re-run when a pinned model changes.

## AI-powered types

### Spot the Hallucination (was Spot the Bug)
The AI (confident mode) answers a question using a source shown in the exercise: "Here's a summary of the article. Trust me, it's all in there."

**Answer modes (difficulty ramps):**
1. **Find:** tap the claim that is not supported by the source (Tap the Part view).
2. **Diagnose:** choose what's wrong: "invented source", "wrong number", "not in the document", "outdated", "quote changed meaning".
3. **Fix:** choose the follow-up that gets a correct answer ("Quote the sentence that supports each point" vs "Are you sure?").
4. **Explain** (live, tier C): one sentence on why it's wrong, graded against the stored explanation.

**Twists:**
- **No hallucination:** about 1 in 5 items is fully supported. The learner taps "All supported".
- **Two hallucinations:** harder levels.
- **"Trust me" pushback:** the AI insists. The learner must hold their answer.
- **Timed:** Daily Catch (the daily puzzle) and duels.

**Hallucination taxonomy** (each item is tagged so it maps to the curriculum): `invented-fact`, `invented-source`, `wrong-number`, `wrong-date`, `unsupported-by-source`, `quote-distorted`, `outdated`, `overgeneralized`, `math-error`, `agreeable-error` (it went along with a false premise in the prompt).

**Grading:** span match for Find, option match for Diagnose and Fix.
**Verified by:** source in the exercise. Every claim is tagged with its supporting source line or `unsupported`. Generated answers are produced by a strong model and then edited so that exactly the tagged claims are unsupported; the reviewer confirms each tag.

**AI for Coding variant (Spot the Bug):** the same view on code. Answer modes and bug taxonomy stay as before (`hallucinated-api`, `missing-await`, `exposed-secret`, and so on), and keys are verified by running code in the sandbox.

### Code Review (AI for Coding only)
Unchanged from the coding-first plan: the AI submits a "pull request"; the learner picks Approve, Bug, Security issue, or Overcomplicated, then taps the problem line. Verified by code execution.

### Prompt Duel (live, kept)
1. Goal card with a small source if needed: "Turn this email into 3 bullet points for your boss. Under 50 words. Keep the deadline."
2. The learner writes a prompt (max 400 characters) or builds it from chips (easier levels).
3. The backend sends it to a real model (cheap default model, small `max_tokens`) acting as a helpful but literal assistant. It returns the answer.
4. **Requirement checks (tier B):** the exercise's stored checks run on the answer: bullet count, word count, required facts present (string or pattern match against the source), forbidden content absent, format valid. Each requirement shows pass or fail.
5. **Prompt score (tier C, advisory):** a structured call scores the prompt 1 to 5 against a stored rubric (goal, audience, constraints, format, context) and returns one better prompt.
6. The learner answers "Did you get what you wanted?" (not graded: the lesson is noticing the gap).
7. XP scales with requirements passed. Retry costs another Spark.

**Verified before publishing:** each Prompt Duel ships with a reference good prompt and reference weak prompts. In recorded runs, the good prompt must pass all requirement checks in at least 80% of runs and the weak prompts must fail at least one check in at least 60%. This proves the checks measure the skill.

**Fallback:** when live AI is unavailable or the cap is hit, the duel becomes a Build the Prompt item with the same goal, and the recorded output for the learner's chip combination is shown.

### Teach It Back (live, kept)
- "In one sentence, why should you check a citation the AI gives you?"
- Tier C: a structured call compares the answer to the stored reference explanation and rubric (key ideas that must appear, misconceptions to flag).
- Returns pass, partial, or fail, the key idea missed, and a one-sentence correction.
- Allowed because the rubric is fixed and stored. Fallback: a multiple choice version of the same question.

### Confused Client (Later)
- The AI plays someone with a vague request. The learner picks clarifying questions, then the best brief. Fits Track 3 well; candidate for the first update.

## Boss level (paid, free preview)
- One per unit, after the checkpoint. A short scenario of 3 to 5 steps around one real task ("Plan a team offsite with AI", "Write a cover letter without inventing experience").
- Steps chain Build the Prompt, Pick the Better Prompt (follow-up mode), Spot the Hallucination, and one Prompt Duel.
- Free users play step 1 as a preview. Steps 2 onward need a paid plan.

## Feedback rules (all types)
- Correct: short positive line, haptic, XP animation. Show the explanation only if useful.
- Wrong: calm state, highlight the relevant part, short explanation, lose a heart (free users, tier A only). Never shame.
- After any prompt exercise, show what the prompt actually got (a recorded or live output) when it helps.
- Every explanation is max 2 short sentences, with a "Learn more" link to the source when relevant.
