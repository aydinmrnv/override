# Curriculum

## Philosophy

Decided 2026-12-04 (see `00-decisions.md`, "Concept-first adaptive path"): the app teaches the **software concepts people need to build with AI**, not how to write code.

- **Concepts, not coding.** Learners learn what the parts of an app are (UI, backend, server, database, API, auth, Git, deploying) and how they fit together. They read code only as much as they need to understand what the AI wrote. Nobody types code by hand at launch.
- **The AI is the exercise.** Every unit pairs a concept with what the AI gets wrong about it, and the learner directs, checks, and fixes the AI's work.
- **Adaptive start.** There is no single persona. A few setup questions place each learner on a learner profile with a start unit. Units before the start point are offered as quick checks. Everyone gets the same lessons.
- **Grounded in real standards.** Every lesson cites the source it is based on.
- **Bite-sized.** A lesson is 3 to 8 minutes. A unit is 5 to 8 lessons plus a checkpoint.
- **Examples use the language that fits.** JavaScript and HTML/CSS for web topics (most AI-built apps are web apps), SQL for databases, shell commands for Git and deploying, Python only where a script is the natural example. No language picker, and no language is taught for its own sake.

**End goal:** after the path, a learner can build and ship real things with AI and understands the parts they are made of.

## The 4-step unit rhythm

Every unit is built around one concept and follows this arc:

1. **Learn the idea.** Teach cards plus tap exercises: Sort It ("where does this live?"), Pick the File, Order the Steps (for example "trace the request"), multiple choice (for example "diagnose the symptom"), and Predict the Output or Tap the Line where reading a few lines of code helps. Exercise types are in `05-exercise-types.md`.
2. **Direct the AI.** Tell the AI what to build: Pick the Better Prompt and Prompt Duel.
3. **Check the AI.** Spot the Bug and Code Review on AI-written work that uses the concept (code, diffs, configs, terminal output).
4. **Fix it with the AI.** Pick the right targeted fix or follow-up prompt for what went wrong. This replaces "fix it by hand": typing code with the code keyboard (Hand Fix) moved to Later.

A unit ends with a **checkpoint** (12 to 15 mixed questions, 80% to pass, also used to test out) and a **boss level** (guide the AI to build a mini project and check each piece). Teach cards are woven in before each new idea. Live AI (Prompt Duel, Build Challenge, Teach It Back) is part of launch (planning round 2).

## Learner profiles and start points

The setup questions in onboarding (the screens and the exact answer-to-profile rule will be specified in `19-screens.md`, S3, by issue #109; the current S3 is the old question set) put each learner on one of three profiles. The profile only decides **where the learner starts** and **which units are offered as quick checks**. Every learner gets the same lessons.

| Profile | Who | Start unit | Units offered as quick checks |
|---|---|---|---|
| **Starter** | Has never shipped anything. May have chatted with an AI. | `u01` What the AI is actually doing | None |
| **Builder** | Uses app builders (Lovable, Bolt, Replit, v0) or AI chat, has a prototype. | `u02` Anatomy of an app | `u01` |
| **Shipper** | Ships real things with an AI editor (Cursor, Windsurf) or a terminal agent (Claude Code, Codex). | `u09` Databases | `u01` to `u08` |

- **Quick check:** 5 items from the unit's checkpoint pool, no hearts. 4 of 5 correct (80%) marks the unit as **skipped**. A skipped unit can still be opened and played any time. The screen will be specified in `19-screens.md` by issue #109.
- **Units before the start point** stay open: the learner can take the quick check, play the lessons, or leave them. They never block the start unit.
- **Test out** stays for every unit: passing the full checkpoint (80%) skips any unit, at any point on the path.
- **Struggling:** a learner who struggles in a unit is offered that unit's prerequisites. The exact rule (for example 3 wrong answers in one lesson) will be specified in `19-screens.md` by issue #109.
- **Redo setup** in Settings re-runs the questions and moves the start point. Completed and skipped units stay as they are.
- **Tool family.** The setup answers also give a tool family: **app builder** (Lovable, Bolt, Replit, v0, AI chat) or **editor and terminal** (Cursor, Windsurf, Claude Code, Codex). It changes examples only in three places: reading project files (`u04`), Git (`u05`), and deploying (`u12`). Different lessons per tool are out of scope at launch.

## Launch unit graph

12 units, shown on the path in this order. **Prerequisites** are the units whose ideas a unit builds on: the path planner uses them to suggest review when a learner struggles, and content review checks that a unit never relies on a concept taught only in a later unit. **Skippable by** lists the profiles that get the unit offered as a quick check (because it comes before their start unit). Any learner can still test out of any unit through its checkpoint.

| # | Id | Unit | Concepts | AI angle | Prerequisites | Skippable by |
|---|---|---|---|---|---|---|
| 1 | `u01` | What the AI is actually doing | Tokens, context windows, prediction, why it sounds confident when wrong, checking its work (run it, test it) | Confident and wrong. If you haven't seen it run, it doesn't work. | None | Builder, Shipper |
| 2 | `u02` | Anatomy of an app | Frontend, backend, database, the journey of one tap from button to database and back | The AI builds every part. Know which part you're looking at. | None | Shipper |
| 3 | `u03` | Telling the AI what to build | Specs, constraints, examples, breaking work into small steps, giving context, iterating, tests as a spec | "Fix it" vs a targeted request. Small steps beat one giant prompt. | `u01`, `u02` | Shipper |
| 4 | `u04` | Reading what the AI wrote | Project structure and files, functions, following data through code, packages and imports, `package.json` | Understand what it wrote before you keep it. Made-up packages and functions. | `u02` | Shipper |
| 5 | `u05` | Save points: Git | Repos, commits, status, diffs, `.gitignore`, undo (restore, revert), branches, merging, conflicts, pull requests, GitHub | Commit before the AI changes things, read its diff, undo what it broke, never commit secrets | `u04` | Shipper |
| 6 | `u06` | The UI | Components, layout, state, forms, accessibility basics | UIs that look right but break on small screens, lose state, or skip labels | `u02`, `u04` | Shipper |
| 7 | `u07` | How apps talk | HTTP, requests and responses, status codes, APIs, JSON, async and `fetch` | Why your data shows up empty (missing `await`, unhandled errors), invented API endpoints | `u02`, `u04` | Shipper |
| 8 | `u08` | Servers and backends | What a server is, routes, serverless functions, where code runs, hosting | Logic the AI put in the frontend that belongs on the server | `u07` | Shipper |
| 9 | `u09` | Databases | Tables, rows, relations, queries, migrations, choosing a database | Missing migrations, wrong relations, data the AI silently drops | `u08` | None |
| 10 | `u10` | Logins, secrets, security | Auth and sessions, permission checks, row-level security, API keys and environment variables, input validation, injection, risky packages | Insecure defaults, leaked keys, trusting the client, fake packages | `u08`, `u09` | None |
| 11 | `u11` | When it breaks | Error messages, stack traces, logs, reproducing a bug, describing a bug, proving the fix with a test | Describe the bug so the AI fixes the right thing, not "it doesn't work" | `u03`, `u04`, `u07` | None |
| 12 | `u12` | Shipping it | Deploying, domains and HTTPS, environments (dev, preview, production), environment variables in production, costs | "Works on my machine", keys missing in production, surprise bills | `u05`, `u08`, `u10` | None |

- **Packages and tests** are not units. Packages fold into `u04` (imports, `package.json`, made-up packages) and `u10` (risky and fake packages). Tests fold into `u01` (checking the AI's work), `u03` (tests as a spec), and `u11` (proving a fix).
- **The path is linear from the start unit.** Finishing, skipping, or testing out of a unit unlocks the next one in the table.
- **Lesson count:** about 6 lessons per unit (Git has 8), around 74 lessons in total. The lesson-by-lesson plan is in `18-lesson-plan.md` (rewritten for this graph in issue #110).
- **Ids** follow `00-decisions.md`: units `u01` to `u12`, lessons `u01-l01`, checkpoints `u01-cp`, boss levels `u01-boss`.

### Standards sources per unit

Lessons cite primary standards and never copy source text. Course and AI-coding sources shape what each unit covers (researched 2026-12-03, remapped to the unit graph 2026-12-04).

| Unit | Primary standards | Course and AI-coding sources |
|---|---|---|
| `u01` | Anthropic docs (context windows, reducing hallucinations) | Anthropic prompt engineering tutorial ch. 8 (avoiding hallucinations); Simon Willison, "Here's how I use LLMs to help me write code" (2025); GitHub Docs, "Review AI-generated code" |
| `u02` | MDN Web Docs (how the web works, client-server overview) | CS50x week 8, Full Stack Open part 0 |
| `u03` | Anthropic prompt engineering docs | Anthropic prompt engineering tutorial; DeepLearning.AI, ChatGPT Prompt Engineering for Developers; Coursera, Generative AI for Software Development; GitHub Copilot prompt engineering (Microsoft Learn); Willison |
| `u04` | MDN (JavaScript functions, modules), npm docs (`package.json`) | CS50P week 0, freeCodeCamp JS (functions); DeepLearning.AI, Pair Programming with an LLM (explaining unfamiliar code); USENIX Security 2025 package hallucination study ("slopsquatting") |
| `u05` | Official Git documentation (Pro Git book), GitHub Docs | MIT Missing Semester (version control), The Odin Project (Git basics); Anthropic Academy, Claude Code in Action (GitHub code review); GitHub Docs, "Review AI-generated code" (review the diff) |
| `u06` | MDN (HTML, CSS layout, forms), WCAG 2.2 | The Odin Project (HTML and CSS), Full Stack Open part 1 (components and state) |
| `u07` | MDN (HTTP, Fetch API, JSON), RFC 9110 (HTTP semantics) | CS50x week 8, Full Stack Open part 2, freeCodeCamp (asynchronous JavaScript); Willison (training cut-offs, outdated APIs) |
| `u08` | MDN (server-side website programming), Supabase Edge Functions docs | Full Stack Open part 3 |
| `u09` | PostgreSQL documentation, SQLite documentation | CS50x week 7 (SQL), Full Stack Open part 13 |
| `u10` | OWASP Top 10, OWASP Cheat Sheet Series, OWASP Top 10 for LLM Applications | CS50x weeks 7 (SQL injection) and 9 (sessions), Full Stack Open part 4 (token auth); Veracode 2025 GenAI code security report and GitGuardian 2025 secrets report (vendor studies: cite as "one study found") |
| `u11` | MDN (JavaScript errors, console) | MIT Missing Semester (debugging), The Odin Project (understanding errors), CS50P weeks 3 (exceptions) and 5 (unit tests); DeepLearning.AI, Pair Programming with an LLM (debugging) |
| `u12` | The Twelve-Factor App (config), MDN (HTTPS), GitHub Docs | MIT Missing Semester (packaging and shipping code), Full Stack Open part 11 (CI/CD) |

Course pages: [CS50x](https://cs50.harvard.edu/x/), [CS50P](https://cs50.harvard.edu/python/), [MIT Missing Semester](https://missing.csail.mit.edu/), [Git documentation](https://git-scm.com/doc), [The Odin Project](https://www.theodinproject.com/paths/foundations/courses/foundations), [freeCodeCamp](https://www.freecodecamp.org/learn), [Full Stack Open](https://fullstackopen.com/en/), [Anthropic prompt tutorial](https://github.com/anthropics/prompt-eng-interactive-tutorial), [GitHub: Review AI-generated code](https://docs.github.com/en/copilot/tutorials/review-ai-generated-code), [Willison](https://simonwillison.net/2025/Mar/11/using-llms-for-code/), [OWASP LLM Top 10](https://genai.owasp.org/llm-top-10/), [The Twelve-Factor App](https://12factor.net/).

## Standards sources (by area)

| Area | Source |
|---|---|
| HTML, CSS, JavaScript, Web APIs, HTTP | MDN Web Docs |
| Accessibility | WCAG 2.2 |
| Security | OWASP Top 10, OWASP Cheat Sheet Series |
| Databases | PostgreSQL and SQLite documentation |
| Configuration and deploying | The Twelve-Factor App, provider docs |
| Git | Official Git documentation (Pro Git book), GitHub Docs |
| Python (scripts only) | Official Python docs, PEP 8 |

## Unit 5 (Git) lesson outline

Git exercises are verified by running real `git` commands in the pipeline sandbox. Terminal output shown in lessons is real output. For the app builder tool family, examples show the builder's version history and GitHub sync next to the same Git ideas; the lessons and answers are the same for everyone.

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

## After launch

- Payments (Stripe concepts, webhooks).
- AI agents and automation (APIs, MCP concepts).
- Code quality and overcomplication (when 40 lines should be 5).
- Building iOS apps with AI (Swift).
- Tool tracks: Cursor, Claude Code, Lovable, Replit workflows (candidates for sponsorship). Different lessons per tool are out of scope at launch.
- Typing code by hand (Hand Fix with the code keyboard), see `03-features.md`.

## Lesson records

Each lesson record includes: id, title, track, unit, concept tags, `basedOn` sources, and an ordered exercise list (static ids or pool references). See `12-data-models.md`.
