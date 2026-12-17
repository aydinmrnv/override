# Product vision

> Rewritten for the pivot on 2026-12-17: the app now mainly teaches people to prompt AI well and use it efficiently and responsibly. Coding with AI is one track, not the core. See `00-decisions.md`.

## One sentence

Override teaches people to get great results from AI (ask clearly, give it the right context, check what it says, and know when not to use it) in five minutes a day, on their phone.

## The problem

1. **Almost everyone uses AI now, and most people use it badly.** They type one vague line, get a generic answer, and either accept it or start a new chat. Nobody taught them how.
2. **AI sounds sure even when it is wrong.** People paste invented facts, fake sources, and wrong numbers into school work, emails, and reports because the answer looked confident.
3. **People don't know what not to share.** Client data, passwords, health details, and private documents get pasted into chat windows without a second thought.
4. **People waste time and money.** They use the biggest model for a one-word task, redo the same chat five times instead of following up, or use AI where a search or a calculator would be faster and right.
5. **Existing "learn AI" apps mostly teach by telling.** Many are video or slide courses, tool tours, or prompt libraries. Practice, when it exists, is graded by another AI with no fixed answer, so learners can't trust the feedback.

## The solution

A Duolingo-style app where:
- **You learn by doing and judging, not by reading about AI.** Short, tap-first exercises: pick the better prompt, predict what the AI will say, spot the made-up claim, choose the best follow-up.
- **The AI is the exercise.** It answers your prompts, confidently and sometimes wrongly. Your job is to direct it, check it, and catch it.
- **Every answer has a fixed, checkable key.** Hallucinations are checked against a source shown in the exercise. "Better prompt" and "what the AI will say" are backed by real recorded model runs in the content pipeline. Open answers are graded against a fixed, stored rubric, never by a live AI's opinion alone.
- **Short daily habit.** Streaks, XP, hearts, a daily puzzle. Five minutes a day.

## Who it's for

**Primary:**
- **Everyday AI users:** people who use ChatGPT, Claude, Gemini, or Copilot at least weekly for work or life and feel they get mediocre results. Office workers, freelancers, small business owners.
- **Students (13+):** people who use AI for studying and writing and need to use it well and honestly.

**Secondary:**
- **Vibe coders and builders:** people who build things with AI tools. Served by the AI for Coding track.
- **Managers and teams** who want a shared baseline for AI use (later: team plans).

**Not for (v1):** ML engineers, people who want to train or fine-tune models, kids under 13.

## What success looks like for a learner

After the core path, a learner can:
1. Explain in plain words what a model is doing (predicting text from tokens and context) and why that makes it sound confident when it is wrong.
2. Write a clear prompt: goal, audience, context, constraints, examples, and output format.
3. Fix a bad answer with a targeted follow-up instead of starting over.
4. Check an answer: find unsupported claims, fake sources, and wrong numbers, and know which tasks need checking most.
5. Pick the right tool and model size for a task, and know when not to use AI at all.
6. Decide what is safe to paste in, and be honest about AI-written work.
7. Use these skills for a real job: writing, research, studying, or coding.

## Competitors (researched December 2026)

The "learn AI" app space is crowded. The lists below come from app roundups written by competitors themselves (Iro AI, Unrot), so treat the details as a starting point, not as verified fact.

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

**For** people who use AI every week **who** feel they get average results or can't tell when it is wrong, **Override is** a five-minute daily app **that** teaches you to prompt clearly, check what the AI says, and use it efficiently and responsibly. **Unlike** other "learn AI" apps, the AI in Override is the exercise itself, every answer has a fixed key backed by real model runs or a source you can see, and it costs $4.99/month.

## Key selling points (use in marketing)

1. "Get better answers from AI in five minutes a day."
2. "Catch the AI when it makes things up." (Spot the Hallucination.)
3. "Every answer is checked, not guessed by another AI." (Fixed keys and rubrics.)
4. "Know what never to paste into a chatbot."
5. "$4.99/month. No weekly plans."

## Risks

| Risk | Mitigation |
|---|---|
| Crowded market, competitors launched first | Sharper promise (checked answers, the AI is the exercise), cheaper price, puzzle content marketing |
| "Better prompt" answers depend on the model and go stale as models change | Back every such answer with recorded runs on pinned models, re-run on model updates, phrase answers as "most likely" (see `05-exercise-types.md`) |
| Prompting advice becomes less needed as models improve | Teach durable skills (clear goals, context, checking, privacy, cost) more than tricks |
| Lesson quality is weak, retention suffers | Owner reviews 100% of content, start with one excellent unit |
| AI costs exceed revenue | Pre-generated and recorded content, Spark caps, cheap models |
| Duolingo or a big AI lab ships a free course | Niche habit app, community, speed |
