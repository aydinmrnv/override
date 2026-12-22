# Curriculum

> **Decided 2026-12-21, for the refocus on software engineering** (see `00-decisions.md`). It replaces the 12-unit AI literacy path from 2026-12-17, which is in git history.

## Philosophy

- **Software engineering first.** Almost every lesson is about building software with AI: directing a coding agent, giving it the right context, designing the system, and proving the result works. General "what AI is and how it works" lessons are out.
- **Taught, then played.** A lesson first shows the idea with a worked example the learner taps through. Then they use it: place a cache, pack a context window, answer a running agent. Nothing is asked before it is taught (Aydin, 2026-12-21).
- **Show the consequence.** A wrong choice plays out. The request stops at the wrong box, the agent edits the wrong file, the context window overflows.
- **Durable skills over tool trivia.** Lessons use ideas from the Claude guides (explore then plan then code, CLAUDE.md, context windows, subagents) and work with any coding agent. No menus, no shortcuts, no version-specific commands as the thing being tested.
- **Checkable.** Every graded answer has a fixed key tied to a cited source.
- **Bite-sized.** A lesson is 3 to 6 minutes. A unit is 5 lessons, a checkpoint, and a boss level.

## Lesson recipe

Every lesson follows this. A test in the app checks points 1 to 3.

1. At least two of its exercises are hands-on: System Design, Pack the Context, Drive the Agent, or Run the Query. Aim for half the lesson.
2. At most two multiple choice questions.
3. It opens with a teach card that has a worked example of 3 to 5 steps. The card explains every idea and technical term the lesson asks about. More cards may follow later in the lesson. Boss levels open with a short story instead.
4. No sorting things into groups.
5. Plain wording (Aydin, 2026-12-21). A question says exactly what to do, in one or two short sentences: "Tap the part that needs an index", not "Tap where the fix goes". No riddles, no double meanings, no term that the lesson has not explained.
6. Ends on something the learner operates, or a short question that applies the idea to a new case.

## Launch path

20 units, 100 lessons. System design and the foundations come first, then building software with AI, then deeper data and computer science (Aydin, 2026-12-22). A unit's place comes from its `order` value, never from its id. Units unlock in order and can be skipped by passing the checkpoint ("test out").

| # | Id | Unit | What the learner can do after | Main exercise types |
|---|---|---|---|---|
| 1 | s05 | How the web works | Trace a request from browser to database and back | System Design |
| 2 | s06 | APIs and data | Design endpoints, tables, and queries an agent can build | System Design, Drive the Agent |
| 3 | s15 | System design: building blocks | Use load balancers, caches, replicas, and queues where they help | System Design |
| 4 | s16 | System design: when things fail | Design for timeouts, retries, limits, and lost machines | System Design, Drive the Agent |
| 5 | s10 | Backend basics | Know what a server does with a request, from checks to background jobs | Drive the Agent, System Design |
| 6 | s01 | Drive a coding agent | Run explore, plan, code, check, commit, and step in when it drifts | Drive the Agent, Pack the Context |
| 7 | s02 | Prompts that ship code | Name the file, the pattern, the limits, and the check | Drive the Agent, Tap the Part, Fill the Blank |
| 8 | s03 | Context: what the AI can see | Choose what goes in the window and keep long jobs on track | Pack the Context, Drive the Agent |
| 9 | s04 | CLAUDE.md and memory files | Write a short memory file and keep it useful | Pack the Context, Drive the Agent |
| 10 | s14 | Git and shipping | Save, branch, merge, check, release, and take back changes | Drive the Agent, System Design |
| 11 | s17 | Make it prove it | Get tests, logs, and evidence before accepting work | Drive the Agent, Predict Output |
| 12 | s18 | Review AI code and keep it safe | Find bugs and holes in a diff, limit what an agent can touch | Spot the Bug, Tap the Part, System Design |
| 13 | s19 | Agents and tools at scale | Add tools, skills, hooks, and more agents only when they pay off | System Design, Drive the Agent |
| 14 | s20 | Design real systems with AI | Take an idea from requirements to a reviewed design | System Design, Drive the Agent, Pack the Context |
| 15 | s07 | Ask questions with SQL | Read and write everyday queries, and catch a wrong one | Run the Query |
| 16 | s08 | Design a database | Turn an idea into tables, links, and rules, and change them safely | Drive the Agent, System Design, Pack the Context |
| 17 | s09 | Fast and safe data | Find out why a query is slow, and keep data correct under load | Drive the Agent, System Design, Run the Query |
| 18 | s11 | Data structures | Pick a list, map, set, stack, queue, tree, or graph for the job | Drive the Agent, System Design |
| 19 | s12 | Algorithms and speed | See when code gets slow with more data, and fix it | Drive the Agent, Predict Output, Tap the Line |
| 20 | s13 | How programs run | Explain bugs with memory, numbers, waiting, threads, and races | Drive the Agent, System Design, Tap the Line |

System design is three full units (`s15`, `s16`, `s20`) and runs through `s05`, `s06`, `s08`, `s09`, `s10`, `s18`, and `s19`. Building with AI is nine units (positions 6 to 14). Data and the backend are four (`s07` to `s10`), computer science and shipping are four (`s11` to `s14`).

## Sources

Lessons link to sources and never copy their text.

| Area | Sources |
|---|---|
| Coding with an agent | Claude Code docs (best practices, common workflows, memory, subagents, hooks, skills, MCP), Anthropic engineering posts (context engineering, building effective agents, long-running agents, writing tools) |
| Prompting | Claude prompting best practices |
| Web architecture | MDN |
| System design | Azure Architecture Center patterns, AWS Builders' Library and docs, The Twelve-Factor App, PostgreSQL docs, Stripe API docs |
| SQL and databases | PostgreSQL docs, Microsoft Learn (normalization), Django docs (query counts), Martin Fowler (changing a live schema) |
| Backend | MDN, The Twelve-Factor App, OWASP Cheat Sheet Series |
| Computer science | MIT OpenCourseWare 6.006, NIST Dictionary of Algorithms and Data Structures, MDN |
| Git and shipping | Pro Git, GitHub Docs, Google SRE books |
| Security | OWASP Cheat Sheet Series |

The exact links are on every unit and lesson in `content/`, and listed in `18-lesson-plan.md`.

## Checkpoints and boss levels

- **Checkpoint:** 12 to 15 items drawn from the unit's own lessons, 80% to pass, no live AI. Also used to test out.
- **Boss level:** one story told in three graded steps that combine the unit's skills. Free learners play the first graded step.

## After launch

Observability, frontend performance, mobile architecture, and longer system design cases (chat, feed, payments, search).

## Learner adaptation

No placement or learner profiles at launch. Testing out through a checkpoint is the only way to skip.

## Claims about models

Lessons avoid claims about what a given model will answer. When a lesson needs one, it comes from a cited guide, or from recorded runs on pinned models (see `05-exercise-types.md`), and the copy says "usually", never "always".
