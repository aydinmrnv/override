# Product vision

> Rewritten 2026-12-21 for the refocus on software engineering. See `00-decisions.md`.

## One sentence

Override teaches people to build real software with AI (direct the agent, give it the right context, design the system, prove it works) in five minutes a day, on their phone.

## The problem

1. **AI writes the code, but people still have to engineer.** Someone has to decide what to build, how the parts fit, and whether the result is right.
2. **People drive coding agents badly.** One vague line, no plan, no check, then ten rounds of "it still doesn't work".
3. **Context is invisible.** Long sessions fill with junk, instructions get lost, and nobody taught people what a memory file is for.
4. **System design is locked behind interview prep.** Load balancers, queues, and retries are taught with long videos and whiteboards, mostly to people who already work as engineers.
5. **Existing apps teach by telling.** Video courses, tool tours, and quizzes. Little of it lets you try a design and see it break.

## The solution

A Duolingo-style app where:
- **You learn by operating things.** Place parts in an architecture and run a request through it. Pack a context window with a real budget. Steer an agent mid-task.
- **Mistakes play out.** You see what a wrong cache or a vague prompt costs, then try again.
- **Every answer has a fixed, checkable key** tied to a published guide or doc, never a live AI's opinion alone.
- **Short daily habit.** Streaks, XP, hearts, a daily puzzle. Five minutes a day.

## Who it's for

**Primary:**
- **Builders who use coding agents:** people shipping apps with Claude Code, Cursor, Copilot, or similar who never learned the engineering underneath.
- **Students and new developers (13+):** learning software engineering in a world where AI writes much of the code.

**Secondary:**
- **Working engineers** who want better habits with agents, or a light system design refresher.
- **Teams** who want a shared way of working with agents (later: team plans).

**Not for (v1):** people who want general AI tips for writing or office work, ML engineers who train models, kids under 13.

## What success looks like for a learner

After the core path, a learner can:
1. Run a coding agent through explore, plan, code, check, and commit, and step in early when it drifts.
2. Write a prompt that names the files, the pattern to follow, the limits, and the check.
3. Decide what belongs in the context window and in a memory file like CLAUDE.md.
4. Trace a request through a web app and say which part owns which job.
5. Sketch a system with load balancing, caching, queues, and replicas, and explain why each part is there.
6. Design for failure: timeouts, retries, limits, and backups.
7. Review AI-written code for bugs and security holes, and ask for proof before accepting it.

## Competitors (researched December 2026)

Researched when the app taught general AI skills. The "learn AI" app space is crowded, and the refocus moves away from the middle of it. The lists below come from app roundups written by competitors themselves (Iro AI, Unrot), so treat the details as a starting point, not as verified fact.

| App | What it does | Price signal | How Override differs |
|---|---|---|---|
| **Iro AI** | Gamified daily lessons on prompting, spotting hallucinations, and AI at work. Paths per tool (ChatGPT, Claude, Gemini, Cursor). Streaks, duels. | Pro $9.99/month or $49.99/year | Closest competitor. Override grades against fixed keys and recorded model runs instead of AI feedback, and costs about half. |
| **Unrot** | Five-minute daily lessons on how AI works, prompting, and real use. Streaks. | Free tier plus paid | Override is built around doing (the AI is the exercise), not reading. |
| **Learn AI by Sololearn** | Bite-sized AI courses plus a prompt playground with feedback. | MAX up to $34.99/month | Override is tap-first and verifiable, and far cheaper. |
| **Synapse, Nexera, Coursiv, EWA, "Learn AI: AI Tools Mastery"** | Short courses, 28-day challenges, tool tours, prompt libraries. Often weekly subscriptions. | $2.99 to $7.99/week, up to $139.99/year | Override has no weekly plans, no tool tours, and a real habit loop. |
| **Brilliant** | Interactive problems, including how neural networks and LLMs work. | Premium subscription | Brilliant teaches how AI works inside. Override teaches how to use it well. |
| **Coursera + DeepLearning.AI, Google AI Essentials** | Video courses with certificates. | Free audit, paid certificates | Desktop and video first. Override is mobile, daily, and hands-on. |
| **Duolingo** | Has not entered AI skills (math, music, chess instead). | n/a | Still the biggest risk if it enters. Move fast. |

Sources: [Iro AI comparison](https://tryiro.com/blog/best-iphone-apps-to-learn-ai), [Unrot comparison](https://www.unrot.co/blogs/best-app-to-learn-ai).

## Positioning

**For** people who build software with AI **who** want to understand and direct what gets built, **Override is** a five-minute daily app **that** teaches agent workflows, context, and system design by letting you operate them. **Unlike** video courses and "learn AI" apps, every lesson is something you play, every answer has a fixed key with a source, and it costs $4.99/month.

## Key selling points (use in marketing)

1. "Learn to build real software with AI in five minutes a day."
2. "Design a system, press run, see if it survives."
3. "Drive a coding agent without wrecking the codebase."
4. "Every answer is checked against a real guide, not guessed by another AI."
5. "$4.99/month. No weekly plans."

## Risks

| Risk | Mitigation |
|---|---|
| Crowded market, competitors launched first | Sharper promise (checked answers, the AI is the exercise), cheaper price, puzzle content marketing |
| Agent tools change fast and lessons go stale | Teach the ideas (context, planning, verification, architecture), cite the guides, keep tool commands out of the answer keys |
| Smaller audience than general AI tips | Builders have a stronger reason to pay and to come back; system design has steady demand |
| Lesson quality is weak, retention suffers | Owner reviews 100% of content, start with one excellent unit |
| AI costs exceed revenue | Pre-generated and recorded content, Spark caps, cheap models |
| Duolingo or a big AI lab ships a free course | Niche habit app, community, speed |
