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
5. Plain wording (Aydin, 2026-12-21). Follow `23-writing-guide.md` for how it should sound. A question says exactly what to do, in one or two short sentences: "Tap the part that needs an index", not "Tap where the fix goes". No riddles, no double meanings, no term that the lesson has not explained.
6. Ends on something the learner operates, or a short question that applies the idea to a new case.

## Launch path

20 units, 100 lessons. System design and the foundations come first, then building software with AI, then deeper data and computer science (Aydin, 2026-12-22). A unit's place comes from its `order` value, never from its id. Units unlock in order (each learner's plan sets the order, see Tailored plans) and can be skipped by passing the checkpoint ("test out").

The path below is the base. Around it grows a pool of more units, grouped by topic, that plans draw from: see `22-lesson-pool.md` (Aydin, 2026-12-22).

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

Mobile architecture, and whatever learners ask for that the pool in `22-lesson-pool.md` does not cover yet.

## Learner adaptation

Every learner gets a plan built from their onboarding answers. See the next section. Passing a checkpoint early ("test out") still skips ahead for everyone.

## Tailored plans

Decided 2026-12-22 (`00-decisions.md`). A plan is an ordered list of units from the launch path. In each unit some lessons are required, and lessons the learner probably knows are optional.

### What onboarding asks

| Question | Answers | What it changes |
|---|---|---|
| What have you built so far? | Nothing yet, something small, an app or site other people use, software is my job | Whether advanced units join the plan, and how much a "yes, I know that" skips |
| How do you use AI to write code? | Not yet, I copy code from a chat, an agent works in my project | How much of the agent units is required |
| What do you want most? | Build and launch my own app, get more out of coding agents, design systems that hold up, understand how software works | The template: which units, in which order |
| Which of these could you explain to a friend? (any number) | Topics in plain words, or none of these | Which lessons become optional |

### Tags and templates: `content/plans.json`

- **Units:** a `topic` (`web`, `agents`, `systemDesign`, `data`, `computerScience`, `git`, `operations`, `security`, `aiFeatures`) and `needs`, the units that must come earlier.
- **Lessons:** a `level`. 1 is the basic idea and its words. 2 is using it in everyday work. 3 is the deep or tricky part.
- **`fromZeroUnitIds`:** the "Start from zero" units. They start every plan of a learner who has built nothing yet, whatever the goal.
- **Templates:** one per goal, with units in order. `experiencedUnitIds` are the advanced units that only learners who have shipped software get.

A new lesson needs one line here. `pnpm bundle-packs` and the pipeline tests fail with the lesson's id until it has one, and fail when a template puts a unit before something it needs.

### Rules (in the app, same answers always give the same plan)

1. Take the goal's template. For "nothing yet", put the `fromZeroUnitIds` units in front. Leave out `experiencedUnitIds` unless the learner has shipped software ("an app or site other people use" or "software is my job").
2. Find the learner's level per topic. Not known: 1. Known: 2, or 3 if they have shipped software. For `agents`, "an agent works in my project" counts as known. A job title alone never counts as knowing a topic.
3. In each unit, lessons at or above that level are required and the others are optional. The most advanced lessons of a unit always stay required, so every unit teaches something.
4. Checkpoints are always part of the plan. They cover the whole unit, so they show whether an optional lesson was worth doing. After a fail, the result lists the lessons to go back to.
5. The units outside the plan follow in their normal order under "More to learn".

### Editing the plan

The learner can add or remove a unit, change the order, make a lesson optional or required, and start over from their answers. Adding a unit also adds the units it needs. Removing a unit moves it to "More to learn" and keeps its progress.

### The plan AI

It uses the same changes as the editor, and code checks every one: the unit or lesson must exist in the pool, an added unit brings the units it needs, and a moved unit stays after what it needs. It never writes lessons and never grades.

- **At the end of onboarding** it may adjust the new plan a little, using the answers and an optional note ("I know React, but databases scare me"): add up to 2 units, move up to 2 to the front, and change up to 5 lessons between required and optional. It can't remove units here. The plan page lists what it changed.
- **In the plan chat** the learner says what they want in their own words. The AI answers in one or two sentences and proposes changes, now including removing units, up to 5 units and 10 lessons at a time. Nothing changes until the learner taps Apply.

### Example plans

| Learner | Plan |
|---|---|
| Nothing built, no AI yet, wants an app | 17 units, 85 lessons, starting with what code is |
| Something small, copies from a chat, knows the web, wants more from agents | 15 units, 71 lessons, starting with driving an agent |
| Software job, uses an agent, knows web, data, and Git, wants more from agents | 19 units, 45 lessons, mostly the deep ones, plus system design |

## Claims about models

Lessons avoid claims about what a given model will answer. When a lesson needs one, it comes from a cited guide, or from recorded runs on pinned models (see `05-exercise-types.md`), and the copy says "usually", never "always".
