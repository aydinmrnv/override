# Curriculum

> **Proposal (2026-12-17), for the pivot to teaching AI prompting and use.** It replaces the 11-unit coding-first path. Nothing here is final until Aydin confirms it; open points are listed at the end and in `00-decisions.md`. The old coding-first plan is in git history (and in `18-lesson-plan.md` until that doc is rewritten).

## Philosophy

- **Do, don't read.** Every idea is practiced with the AI within a minute of being introduced.
- **The AI is the exercise.** Learners direct it, predict it, check it, and catch it.
- **Durable skills over tricks.** Teach what works on every model (clear goal, context, format, checking, privacy, cost). Avoid magic phrases and tool trivia that go stale.
- **Tool-neutral.** Examples mention ChatGPT, Claude, Gemini, and Copilot as content, never as brand strings. Lessons never depend on one vendor's buttons or menus.
- **Checkable.** Every graded answer has a fixed key (see `05-exercise-types.md`). Claims about model behavior are backed by recorded runs, not by what we think models do.
- **Bite-sized.** A lesson is 3 to 6 minutes. A unit is 5 or 6 lessons plus a checkpoint.

## What happened to the old tracks

Old Track 2, "How AI writes code" (how AI works, hallucinations, asking well, breaking work down, giving context, iterating), was already about prompting. It is generalized beyond code and becomes the **core** of the new curriculum (Tracks 1 to 4 below). The six coding tracks (Foundations, Reading and reviewing AI code, How apps work, Debugging, Security for vibe coders, Shipping) **shrink to one track: AI for Coding**, inside Track 7.

## The unit rhythm

The old rhythm (learn by hand, direct the AI, check the AI, fix by hand) becomes:

1. **Learn the idea.** A teach card and quick taps (multiple choice, sort it, tap the part).
2. **Direct the AI.** Pick the Better Prompt, Build the Prompt, then Prompt Duel.
3. **Predict and check the AI.** Predict What the AI Will Say, Spot the Hallucination.
4. **Fix it with a follow-up.** Pick the follow-up that repairs a bad answer, instead of starting over.

A unit ends with a **checkpoint** (12 to 15 mixed items, 80% to pass, also used to test out) and a **boss level** (a short multi-step scenario).

## Standards sources

Lessons link to sources and never copy their text.

| Area | Sources |
|---|---|
| How models work | Anthropic and OpenAI docs on tokens and context windows, the providers' own tokenizers (used to verify token counts), model cards and system cards |
| Prompting | Anthropic prompt engineering docs and interactive tutorial, OpenAI prompt engineering guide, Google Gemini prompting strategies, Microsoft Learn prompt engineering, DeepLearning.AI "ChatGPT Prompt Engineering for Developers" |
| Checking output | NIST AI 600-1 Generative AI Profile ("confabulation" risk), published cases of fabricated citations (for example the 2023 Mata v. Avianca court sanctions), provider docs on knowledge cutoffs |
| Efficiency and cost | Provider pricing and model comparison pages (prices change: lessons teach ratios and habits, not exact prices) |
| Responsible use | OWASP Top 10 for LLM Applications (prompt injection, sensitive information disclosure), provider privacy and data use policies, NIST AI RMF, university academic integrity guidance on AI use |
| AI for Coding | The old coding sources (MDN, OWASP, Python docs, Git docs, GitHub "Review AI-generated code", Simon Willison) |

## Tracks

### Track 1: How AI models work
1. **Prediction, not knowledge:** the model predicts the next piece of text, it does not look things up
2. **Tokens:** what a token is, why long inputs cost more, why it miscounts letters
3. **Context:** the model only knows what is in the conversation, plus its training; context windows and "forgetting"
4. **Knowledge cutoff and tools:** why it doesn't know yesterday's news, and what web search or file tools change
5. **Confident and wrong:** why fluent text is not evidence, and why it rarely says "I don't know"
6. **Randomness:** the same prompt can give different answers

### Track 2: Writing clear prompts
1. **Say the goal:** what you want and why
2. **Who it's for:** audience and tone
3. **Constraints:** length, must include, must avoid
4. **Show an example:** one good example beats three adjectives
5. **Ask for a format:** bullets, table, JSON, a draft with options
6. **Break it down:** one big ask vs several small steps

### Track 3: Context and follow-ups
1. **What to give it:** the document, the data, the background it can't guess
2. **What to leave out:** noise that pulls the answer off course
3. **Follow up, don't start over:** targeted fixes ("shorter, keep point 2") instead of "try again"
4. **Ask it to ask you:** let the AI ask clarifying questions first
5. **Long chats drift:** when a fresh chat with a summary is better
6. **Reusable instructions:** custom instructions, projects, saved prompts (concept, not menus)

### Track 4: Checking AI output
1. **Hallucinations:** invented facts, quotes, numbers, and names
2. **Fake sources:** citations and links that don't exist or don't say that
3. **Grounding:** check claims against a source you trust, and ask the AI to quote it
4. **Math, dates, and counts:** where models slip, and when to use a calculator
5. **Agreeable by default:** it tends to agree with you; ask for the strongest counter-argument
6. **When not to trust it:** medical, legal, financial, safety, and anything recent

### Track 5: Using AI efficiently
1. **Right tool for the job:** chat assistant, search, calculator, spreadsheet, or a specialist tool
2. **Right model size:** small and fast vs large and slow, and when each is worth it
3. **Cost and time:** tokens, limits, and why a clear first prompt is the cheapest prompt
4. **Reuse what works:** templates and saved instructions
5. **When not to use AI:** tasks that are faster, cheaper, or more honest without it

### Track 6: Using AI responsibly
1. **What not to paste in:** passwords, client data, health details, other people's private information
2. **Where your data goes:** training opt-outs, retention, work vs personal accounts (concepts, not vendor menus)
3. **Honesty about AI-written work:** school, work, and disclosure norms
4. **Bias and fairness:** how training data shows up in answers
5. **Prompt injection:** when a document or web page tells the AI what to do
6. **Images, voices, and deepfakes:** consent and checking what is real

### Track 7: AI for specific jobs
Each job is its own short track of 3 to 6 units that applies Tracks 1 to 6 to one kind of work.
- **AI for Writing:** drafting, editing your own voice, emails, summaries, feedback without losing your meaning
- **AI for Research:** finding sources, checking them, summarizing papers and articles, comparing claims
- **AI for Studying:** explanations at your level, practice questions, flashcards, using it to learn rather than to skip learning
- **AI for Coding** (the old coding tracks, condensed): specs and small steps, reading what the AI wrote, spotting its bugs and made-up packages, secrets and security basics, Git save points, testing before you trust it

## Launch path (proposed)

12 units, about 66 lessons. Tracks 1 to 6 are the core path everyone follows. Two job units close the path. Units unlock in order and can be skipped by passing the checkpoint ("test out").

| # | Unit | Track | Main exercise types | How the answers are checked |
|---|---|---|---|---|
| 1 | What the AI is actually doing | 1 | Teach cards, multiple choice, Predict What the AI Will Say | Facts from provider docs; predictions from recorded runs |
| 2 | Tokens, context, and memory | 1 | Sort It, Predict What the AI Will Say, multiple choice | Token counts from real tokenizers; recorded runs |
| 3 | Say what you want | 2 | Pick the Better Prompt, Build the Prompt, Prompt Duel | Recorded runs scored by fixed checks; Prompt Duel requirement checks |
| 4 | Examples and formats | 2 | Pick the Better Prompt, Build the Prompt, Prompt Duel | Same as unit 3 |
| 5 | Context and follow-ups | 3 | Pick the Better Prompt (follow-up mode), Tap the Part, Prompt Duel | Recorded multi-turn runs |
| 6 | Catch the made-up stuff | 4 | Spot the Hallucination (all modes), Teach It Back | Claims checked against the source shown in the exercise |
| 7 | When not to trust it | 4 | Sort It, Spot the Hallucination, Predict What the AI Will Say | Sources in the exercise; recorded runs |
| 8 | Fast, cheap, and right | 5 | Sort It, multiple choice, Pick the Better Prompt | Authored keys checked against provider docs (ratios, not prices) |
| 9 | What not to paste | 6 | Sort It, Tap the Part, multiple choice | Authored keys tied to a cited policy or guideline |
| 10 | Honest and fair use | 6 | Multiple choice, Teach It Back, Order the Steps | Authored keys; Teach It Back fixed rubric |
| 11 | AI for Writing | 7 | Prompt Duel, Pick the Better Prompt, Spot the Hallucination | Requirement checks; recorded runs; source in exercise |
| 12 | AI for Coding | 7 | Spot the Bug (code variant of Spot the Hallucination), Pick the Better Prompt, Code Review | Code executed in the pipeline sandbox (as before) |

**After launch (first updates):** AI for Studying, AI for Research, more AI for Coding units (Git, debugging, security), prompt injection and agents in depth.

## Learner adaptation

Out of scope for this proposal. The M3b plan (setup questions, learner profiles, quick checks to skip units) was written for the coding-first path. Whether to keep placement at launch is an open question in `00-decisions.md`. Until then, "test out" through the unit checkpoint is the only way to skip.

## Model-dependent content

Some answers depend on how real models behave today. Rules for that content:
- The pipeline records real runs on a fixed set of pinned models (see `05-exercise-types.md`, "Recorded runs").
- Copy says "most likely" or "usually", never "always", for model behavior.
- Each model-dependent exercise stores the models and date it was verified on. When a pinned model is retired or updated, its exercises are re-run and re-reviewed before the next content pack.

## Open questions for this curriculum

1. Which job units ship at launch (proposed: Writing and Coding).
2. Whether 12 units is the right launch size, given the June 2027 target.
3. Which models are pinned for recorded runs (proposed: one cheap and one large model from two providers).
4. Whether placement and learner profiles (M3b) stay in launch scope.
