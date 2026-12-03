# Curriculum

## Philosophy

- **Understanding over syntax.** Learners should be able to explain why code works, not just recognize it.
- **Hand + AI, always together.** Every unit follows the 4-step rhythm below.
- **Grounded in real standards.** Every lesson cites the source it is based on.
- **Bite-sized.** A lesson is 3 to 8 minutes. A unit is 5 to 8 lessons plus a checkpoint.
- **Concepts, not a language.** The app teaches how code and AI-built apps work, not a language's syntax. Each exercise uses the language that fits the topic: JavaScript and HTML/CSS for web topics (most AI-built apps are web apps, and learner builds can render in-app later), Python for scripts and data. No language picker.

## The 4-step unit rhythm

Every unit is built around one concept and follows this arc:

1. **Learn it by hand.** Small tap-based exercises: predict output, fill the blank, order steps, tap the line.
2. **Direct the AI.** Prompt the AI to produce something that uses the concept (Prompt Duel, pick-the-better-prompt).
3. **Check the AI.** Spot the Bug and Code Review on AI-written code that uses the concept.
4. **Fix it by hand.** Correct the bug or extend the code yourself with the code keyboard.

A unit ends with a **checkpoint** (mixed review) and a **boss level** (mini build).

**At launch** all four steps use their full exercise types, including live AI (Prompt Duel, Build Challenge, Teach It Back) and typed fixes with the code keyboard (decided 2026-12-03, planning round 2). Teach cards are woven in before each new idea. A unit ends with a checkpoint (80% to pass, also used to test out) and a boss level. The lesson-by-lesson outline for all 11 units is in `18-lesson-plan.md`.

## Standards sources

| Area | Source |
|---|---|
| HTML, CSS, JavaScript, Web APIs, HTTP | MDN Web Docs |
| Accessibility | WCAG 2.2 |
| Security | OWASP Top 10, OWASP Cheat Sheet Series |
| JavaScript style | Consistent lint rules (ESLint recommended config) |
| Python | Official Python docs, PEP 8 |
| Swift (later) | Swift.org docs, Swift API Design Guidelines |
| Git | Official Git documentation (Pro Git book), GitHub Docs |

Lessons link to sources. They never copy source text verbatim.

## Tracks

### Track 1: Foundations (free core)
1. **How code runs:** instructions, order, the idea of a program
2. **Values and variables:** strings, numbers, booleans, `let`/`const`
3. **Decisions:** `if`/`else`, comparison, truthy/falsy
4. **Repetition:** loops, off-by-one, infinite loops
5. **Functions:** inputs, outputs, return vs log
6. **Collections:** arrays, objects, JSON
7. **Checkpoint: read a whole program**

### Track 2: How AI writes code (core differentiator)
1. **How AI actually works:** tokens, context, prediction, why it sounds confident when wrong
2. **Hallucinations in code:** made-up functions, outdated APIs, invented packages
3. **Asking well:** turning a fuzzy idea into a clear spec, constraints, examples
4. **Breaking work down:** small steps, one change at a time
5. **Giving context:** what to tell the AI about your project
6. **Iterating:** reading the output, asking for targeted fixes instead of "fix it"

### Track 3: Reading and reviewing AI code
1. **Skimming code you didn't write:** structure first, details later
2. **Tracing:** following values through a function
3. **Spotting logic bugs:** edge cases, empty inputs, off-by-one
4. **Spotting overcomplication:** when 40 lines should be 5
5. **Async basics:** promises, `await`, why data shows up empty
6. **Code review habits:** what to check every time

### Track 4: How apps work
1. **Frontend vs backend**
2. **HTML structure and semantics**
3. **CSS layout basics** (flexbox)
4. **The DOM and events** (buttons, forms)
5. **HTTP and APIs:** requests, responses, status codes, JSON
6. **Databases:** tables, rows, queries, why you need one
7. **Auth:** what login actually does

### Track 5: Debugging
1. **Reading error messages**
2. **Stack traces**
3. **Console logging and inspecting values**
4. **Reproducing a bug**
5. **Asking AI for a targeted fix** (with the error, the code, what you expected)

### Track 6: Security for vibe coders
1. **Secrets:** API keys, environment variables, why keys never go in frontend code
2. **Input validation**
3. **Injection** (SQL, HTML/XSS) at a conceptual level
4. **Auth mistakes:** trusting the client, missing permission checks
5. **Database access rules** (row-level security concept)
6. **Dependencies:** what packages are, why AI-suggested packages can be fake or malicious

### Track 7: Shipping
1. **Git basics:** commit, history, undo
2. **Branches** and why you try changes safely
3. **Deploying a site**
4. **Environment variables in production**
5. **Domains and HTTPS**

### Later tracks
- Payments (Stripe concepts, webhooks)
- AI agents and automation (APIs, MCP concepts)
- Python foundations
- Building iOS apps with AI (Swift)
- Tool tracks: Cursor, Claude Code, Lovable, Replit workflows (candidates for sponsorship)

## MVP scope

Decided 2026-12-03: **11 units, AI-first, with basics woven in.** Each unit pairs a real software engineering concept taught by trusted intro courses with what AI gets wrong about it. Vibe coders already build with AI, so the path starts with AI-written code and brings in foundations when a unit needs them.

| # | Unit | Software concept | AI angle | Languages |
|---|---|---|---|---|
| 1 | Code that runs vs code that looks right | Programs, order, variables, types | AI sounds sure even when it is wrong. Predict before you trust. | JS |
| 2 | Decisions and edge cases | Conditionals, booleans, comparison, truthy/falsy | AI forgets empty, null, and zero | JS |
| 3 | Loops and collections | Loops, arrays/lists, objects/dicts, JSON | Off-by-one, changing a list while looping over it | JS, Python |
| 4 | Functions and code you didn't write | Parameters, return vs print, tracing values, reading structure | Understand a function the AI wrote before you use it | JS |
| 5 | Telling the AI what to build | Requirements and specs, constraints, breaking work down | Context, examples, iterating in small steps | JS |
| 6 | Save points: Git | Repos, commits, status, diffs, `.gitignore`, undo (restore, revert), branches, merging, conflicts, pull requests, GitHub | Commit before the AI changes things, read its diff, undo what it broke, never commit secrets | Git |
| 7 | Errors and debugging | Error messages, stack traces, exceptions, logging, reproducing a bug | Asking for a targeted fix, not "fix it" | JS, Python |
| 8 | How apps talk | Client and server, HTTP, APIs, JSON, async and fetch | Why your data shows up empty (missing `await`, unhandled errors) | JS |
| 9 | Packages and dependencies | Libraries, installing packages, versions | Made-up packages and outdated APIs | JS, Python |
| 10 | Tests: proof it works | Unit tests, test cases, tests as a spec | AI deletes or skips tests; verify before you ship | JS, Python |
| 11 | Data, logins, and secrets | Databases, SQL injection, sessions and auth, API keys and env vars | Insecure defaults, leaked keys, trusting the client | JS, HTML, SQL |

About 68 lessons (Unit 6, Git, has 8). Quality over quantity. The existing sample content (`t1-u2`, "Values and variables") becomes source material for Unit 1.

**After launch (first update):** deploying and environment variables, databases in depth, code quality and overcomplication.

### Unit 6 (Git) lesson plan

Git exercises are verified by running real `git` commands in the pipeline sandbox. Terminal output shown in lessons is real output.

| Lesson | Goal | Exercise types |
|---|---|---|
| 1. Save points | What a repo and a commit are, and why you commit before the AI changes things | Concept checks, order the steps |
| 2. status, add, commit | The everyday loop | Predict what `git status` shows, order the steps |
| 3. Reading a diff | What did the AI actually change? | Tap the line in a diff, Code Review |
| 4. `.gitignore` and secrets | Keep keys and junk out of the repo | Spot the Bug (committed `.env`), pick the right `.gitignore` |
| 5. Undo | `restore`, `revert`, and when to use which | Pick the right undo, predict the result |
| 6. Branches | Try AI changes safely on a branch | Order the steps, predict which branch you're on |
| 7. Merging and conflicts | Read a conflict and pick the right resolution | Tap the conflict markers, pick the resolution |
| 8. Pull requests and GitHub | Push, open a PR, review the AI's PR before merging | Code Review, order the steps |
| Checkpoint | Mixed review | All of the above |

### Course sources per unit

The units follow what trusted courses agree on (researched 2026-12-03). Lessons cite primary standards (MDN, Python docs, OWASP) and never copy course text.

| Unit | Foundation courses | AI-assisted coding sources |
|---|---|---|
| 1 | CS50P week 0, freeCodeCamp JS (variables, strings, booleans, numbers), The Odin Project JS basics | Simon Willison, "Here's how I use LLMs to help me write code" (2025): "If you haven't seen it run, it's not a working system"; Anthropic prompt engineering tutorial ch. 8 (avoiding hallucinations) |
| 2 | CS50P week 1, freeCodeCamp JS, The Odin Project | GitHub Docs, "Review AI-generated code" (ignored constraints, code that looks right but misses intent) |
| 3 | CS50P week 2, freeCodeCamp JS (arrays, objects, loops), The Odin Project | DeepLearning.AI, AI Python for Beginners (module 2) |
| 4 | CS50P week 0, freeCodeCamp JS (functions) | DeepLearning.AI, Pair Programming with an LLM (technical debt: explaining unfamiliar code); Google, Gemini Code Assist (explain code) |
| 5 | (requirements and specs: not a unit in intro courses) | Anthropic prompt engineering tutorial; DeepLearning.AI, ChatGPT Prompt Engineering for Developers; Coursera, Generative AI for Software Development (pair-coding with an LLM); GitHub Copilot prompt engineering (Microsoft Learn); Willison |
| 6 | MIT Missing Semester (version control: Git), The Odin Project (Git basics, commit messages), Full Stack Open part 11 (CI/CD) | DeepLearning.AI and Anthropic, Claude Code course (git worktrees, GitHub integration); Anthropic Academy, Claude Code in Action (GitHub code review); GitHub Docs, "Review AI-generated code" (review the diff) |
| 7 | CS50P week 3 (exceptions), MIT Missing Semester (debugging and profiling), The Odin Project (understanding errors), freeCodeCamp (debugging JavaScript) | DeepLearning.AI, Pair Programming with an LLM (debugging) |
| 8 | CS50x week 8 (HTTP), Full Stack Open parts 0 and 2, freeCodeCamp (asynchronous JavaScript) | Willison (training cut-offs, outdated APIs) |
| 9 | CS50P week 4 (libraries), MIT Missing Semester (packaging and shipping code) | Coursera, Generative AI for Software Development, course 2 (dependency management); GitHub Docs, "Review AI-generated code" (check packages exist); USENIX Security 2025 package hallucination study ("slopsquatting") |
| 10 | CS50P week 5 (unit tests), Full Stack Open parts 4 and 5 | Testing AI output is the most-taught skill across AI coding courses (GitHub, Anthropic, DeepLearning.AI, Microsoft Learn, Google, Willison) |
| 11 | CS50x weeks 7 (SQL, SQL injection) and 9 (sessions), Full Stack Open parts 3, 4 (token auth), 13 | OWASP Top 10 and OWASP Top 10 for LLM Applications (LLM05 improper output handling); Veracode 2025 GenAI code security report and GitGuardian 2025 secrets report (vendor studies: cite as "one study found") |

Course pages: [CS50x](https://cs50.harvard.edu/x/), [CS50P](https://cs50.harvard.edu/python/), [MIT Missing Semester](https://missing.csail.mit.edu/), [Git documentation](https://git-scm.com/doc), [The Odin Project](https://www.theodinproject.com/paths/foundations/courses/foundations), [freeCodeCamp](https://www.freecodecamp.org/learn), [Full Stack Open](https://fullstackopen.com/en/), [Anthropic prompt tutorial](https://github.com/anthropics/prompt-eng-interactive-tutorial), [GitHub: Review AI-generated code](https://docs.github.com/en/copilot/tutorials/review-ai-generated-code), [Willison](https://simonwillison.net/2025/Mar/11/using-llms-for-code/), [OWASP LLM Top 10](https://genai.owasp.org/llm-top-10/).

## Old sample outline (superseded by `18-lesson-plan.md`)

**Unit: Values and variables (Track 1, Unit 2)**

| Lesson | Exercises (types) | Goal |
|---|---|---|
| 1. What is a variable | concept check, predict output x4, fill blank x3 | A variable is a named box for a value |
| 2. Changing values | predict output x5, order steps x2, tap the line x2 | Reassignment, `let` vs `const` |
| 3. Types of values | multiple choice x3, predict output x4 (string + number gotchas) | Strings vs numbers, `"2" + 2` |
| 4. Ask the AI | pick the better prompt x3, Prompt Duel x1 | Directing AI to write variable code clearly |
| 5. Catch the AI | Spot the Bug x4, Code Review x2 | AI mistakes with variables (const reassignment, wrong type) |
| 6. Fix it yourself | hand-fix with code keyboard x4 | Correct bugs by typing small fixes |
| Checkpoint | mixed x12 | Mastery check, earns unit badge |

Each lesson record includes: id, title, track, unit, concept tags, `basedOn` sources, ordered exercise list (static ids or pool references). See `12-data-models.md`.
