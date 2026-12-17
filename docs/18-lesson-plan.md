# Lesson plan (launch units)

> Rewritten 2026-12-17 for the pivot to teaching AI prompting and use (issue #110). The 11-unit coding-first plan is in git history. Unit 1 is specified in full because it is the vertical slice. Units 2 to 12 are outlines; each gets its full table in its content issue (#139 to #149) before authoring.

Lesson-by-lesson outline for the 12 launch units. This is the authoring spec: the pipeline turns each row into lesson JSON and generation specs. Unit list and rhythm come from `04-curriculum.md`. Exercise types and grading tiers come from `05-exercise-types.md`. Payloads and prefixes come from `12-data-models.md`. Decisions come from `00-decisions.md` (Pivot follow-ups).

## How to read this doc

- One section per unit: a header (goal, prerequisites, sources, AI angle), a lesson table, a checkpoint row, and a boss level.
- **Step** is the lesson's main place in the rhythm and maps to the lesson `step` field: **L** learn the idea (`learnIdea`), **D** direct the AI (`directAI`), **C** predict and check the AI (`checkAI`), **F** fix it with a follow-up (`fixFollowUp`).
- **Sequence** is the exercise order. `pbp×3` means three Pick the Better Prompt items. `TC` is a teach card. `pbp-f` is Pick the Better Prompt in follow-up mode.
- **Graded** counts every item except `TC`. Target: 8 to 12 graded items, at most 15 screens, 3 to 6 minutes.
- **Live AI** lists live exercises and the fallback served when the learner is out of Sparks or the daily AI cap is hit.
- **Verified by** says how the lesson's keys are checked: **R** recorded runs, **S** source in the exercise, **F** cited fact, **X** code execution.
- **basedOn** is the primary source. Lessons cite sources, they never copy them.

### Ids

| Thing | Pattern | Example |
|---|---|---|
| Unit | `u01` to `u12` | `u06` |
| Lesson | `<unit>-l<nn>` | `u06-l03` |
| Checkpoint | `<unit>-cp` | `u06-cp` |
| Boss level | `<unit>-boss` | `u06-boss` |
| Exercise | `<prefix>_<unit>_<nnnn>` | `sth_u06_0012` |

Type prefixes are in `12-data-models.md` ("Type prefixes (pivot)").

### Lesson anatomy

1. **Teach card** right before each new idea: 2 to 3 sentences plus a tiny example prompt or answer (max 6 lines). Any AI output shown on a teach card is a real recorded output.
2. **Quick taps** on that idea (mc, srt, ttp, ord, fb).
3. **AI exercises**: direct it (pbp, btp, pd), predict it (pws), check it (sth).
4. **Fix**: end on a follow-up or explain beat (pbp-f, sth Fix mode, tib) when the idea allows it.

Lessons unlock in order. Any unit can be skipped by passing its checkpoint.

### Sparks and hearts reminder

Prompt Duel 1, Teach It Back 1, Spot the Hallucination Explain 1. Free: 10 Sparks per day. Paid: 1,500 per month. Out of Sparks or past the daily AI cap, the fallback runs and no Spark is charged. Pool items (sth) follow the pool rules in `08-monetization.md`. Only fixed-key (tier A) answers cost a heart. Checkpoints never use live AI.

### How the pipeline consumes this doc

1. Each unit header becomes `content/units/uNN.json`.
2. Each lesson row becomes `content/lessons/uNN-lNN.json`; the sequence expands into exercise refs.
3. Sequence counts feed `content/generation/specs/uNN.json`. Pools are sized at 3 times the slots that use them.
4. Every item passes verification (`pnpm content verify`, including recorded-run thresholds) and owner review before it ships.

---

## u01: What the AI is actually doing

- **Goal:** After this unit you can explain in plain words that the AI predicts likely text, and you stop trusting an answer just because it sounds sure.
- **Prerequisites:** none (first unit, the vertical slice).
- **Sources:** Anthropic and OpenAI docs on how models generate text and on tokens; NIST AI 600-1 ("confabulation"); provider docs on knowledge cutoffs; Mata v. Avianca (2023) for fabricated citations.
- **AI angle:** the AI sounds equally sure when it is right and when it is wrong. Predict before you trust.

| Id | Step | Title | Learning goal | Sequence | Live AI (fallback) | Verified by | basedOn |
|---|---|---|---|---|---|---|---|
| u01-l01 | L | Predicting, not looking up | The AI writes the most likely next words; it does not look facts up unless it has a search tool | TC, mc×2, pws×2, TC, srt×1, ttp×2, mc×1 | none | F, R | Provider docs: how models generate text |
| u01-l02 | L | Tokens | Text is split into tokens; that is why it miscounts letters and why long chats cost more | TC, mc×2, pws×2, TC, ord×1, fb×2, mc×1 | none | F (real tokenizer), R | Provider docs: tokens |
| u01-l03 | C | Confident and wrong | Fluent text is not evidence; the AI fills gaps with plausible inventions | TC, pws×2, sth×3, TC, srt×1, sth×2 | none | S, R | NIST AI 600-1: confabulation |
| u01-l04 | D | Ask it better | A clear goal and a format beat a one-line question | TC, pbp×3, TC, btp×2, pd×1, pbp×1 | pd (fallback: btp with recorded output) | R | Anthropic prompt docs: be clear and direct |
| u01-l05 | C | Same question, different answer | The same prompt can give different answers; ask twice or ask for its uncertainty when it matters | TC, pws×2, mc×2, TC, sth×2, sth+ex×1, pbp×1 | sth+ex (fallback: Diagnose mode) | R, S | Provider docs: sampling and temperature |
| u01-l06 | F | Catch it and fix it | When the answer is wrong, a targeted follow-up fixes it faster than starting over | TC, sth×2, pbp-f×3, TC, tib×1, mc×1 | tib (fallback: mc of the same question) | S, R | Anthropic prompt docs: chain prompts and iterate |

Targets (hallucination tags and misconceptions): `invented-fact`, `invented-source`, `wrong-number`; "the AI looks things up", "it would tell me if it wasn't sure", "a new chat fixes it".

**Checkpoint u01-cp:** 13 items: mc×3, pws×2, srt×1, ttp×1, sth×3, pbp×2, ord×1. Pass at 80% (11 of 13). No live AI.

**Boss u01-boss: The confident intern.** A scenario: you ask the AI for facts about a topic for a short report.
1. `btp`: build the prompt (goal, audience, format).
2. `pws`: predict what it will do with "include sources".
3. `sth`: find the invented source in its answer (source: a short real reference list).
4. `pbp-f`: pick the follow-up that gets a checkable answer.

Free preview: step 1. Every step is tier A, so the boss has no live AI and costs 0 Sparks.

---

## Units 2 to 12 (outlines)

Each outline lists the lessons and the main exercise types. The full table (sequence, fallbacks, sources) is written in the unit's content issue before authoring.

### u02: Tokens, context, and memory (#139)
Prerequisite: u01. Lessons: What the AI can see (context), Context windows and forgetting, Knowledge cutoff, What tools change (search, files), Long chats drift, Start fresh with a summary. Types: srt, pws, mc, ttp, pbp-f. Verified by F, R.

### u03: Say what you want (#140)
Prerequisite: u01. Lessons: Say the goal, Who it's for, Constraints, Must include and must avoid, One ask or several steps, Putting it together. Types: pbp, btp, pd, ttp. Verified by R. Prompt Duel in lessons 3 and 6.

### u04: Examples and formats (#141)
Prerequisite: u03. Lessons: Show one example, Bad examples teach bad habits, Ask for a format, Tables and lists, Structured output (JSON for tools), Drafts with options. Types: pbp, btp, fb, pd, pws. Verified by R.

### u05: Context and follow-ups (#142)
Prerequisite: u03. Lessons: Give it the document, Leave out the noise, Targeted follow-ups, Ask it to ask you, Reusable instructions, When to start over. Types: pbp-f, ttp, btp, pd, mc. Verified by R, F.

### u06: Catch the made-up stuff (#143)
Prerequisite: u01. Lessons: Invented facts, Fake sources, Wrong numbers, Quotes that changed meaning, Ask it to quote the source, All supported (trust when you checked). Types: sth (all modes), sth+ex, tib, pbp-f. Verified by S.

### u07: When not to trust it (#144)
Prerequisite: u06. Lessons: Math and counting, Dates and recent events, It agrees with you, High-stakes topics, Ask for the counter-argument, Verify with another source. Types: srt, sth, pws, pbp-f, mc. Verified by S, R, F.

### u08: Fast, cheap, and right (#145)
Prerequisite: u03. Lessons: Right tool for the job, Small model or big model, Tokens are money and time, The cheapest prompt is a clear one, Reuse what works, When not to use AI. Types: srt, mc, pbp, ord. Verified by F (ratios and habits, never exact prices).

### u09: What not to paste (#146)
Prerequisite: u01. Lessons: Secrets and passwords, Other people's data, Work and client data, Where your data goes, Scrub before you paste, Prompt injection basics. Types: srt, ttp, mc, pbp. Verified by F (OWASP LLM Top 10, provider policies).

### u10: Honest and fair use (#147)
Prerequisite: u09. Lessons: School rules, Work disclosure, Your voice vs its voice, Bias in answers, Images and deepfakes, Using AI to learn, not skip learning. Types: mc, ord, tib, srt, sth. Verified by F, S.

### u11: AI for Writing (#148)
Prerequisite: u05, u06. Lessons: Drafting from notes, Editing without losing your voice, Emails that get answers, Summaries you can trust, Feedback on your writing. Types: pd, pbp, pbp-f, sth, btp. Verified by R, S.

### u12: AI for Coding (#149)
Prerequisite: u05, u06. Lessons: Spec before code, Small steps, Spot the bug, Made-up packages and APIs, Secrets in code, Test before you trust. Types: stb, cr, pbp, po, sth. Verified by X (JavaScript in the sandbox), R. Boss chains stb, cr, and pbp (no Build Challenge).

---

## Assumptions

1. 6 lessons per unit except where an outline lists 5.
2. Boss levels never use live AI unless a step is a Prompt Duel; u01's boss has none.
3. Checkpoint pass at 80% rounds up (11 of 13, 12 of 14, 12 of 15), as before.
4. The u01 checkpoint has no live AI and no Teach It Back.
5. Unit prerequisites are for ordering only; every learner follows the same order and can test out of any unit.
