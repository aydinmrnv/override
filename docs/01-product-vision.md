# Product vision

## One sentence

Override teaches people the software concepts they need to build and ship real things with AI (Git, UI, backends, servers, databases, APIs, logins, deploying), so they understand the parts of what the AI built, in five minutes a day, on their phone.

## The problem

1. **AI writes most new code for beginners now.** People build apps with Cursor, Claude Code, Lovable, Replit, v0, and ChatGPT without being able to read the result.
2. **When it breaks, they are stuck.** They don't know which part of the app is broken (UI, server, database), can't read an error or a log, can't judge whether the AI's fix is right, and don't notice when the AI exposed their API key.
3. **Learn-to-code apps haven't caught up.** They teach syntax the old way, often by typing code on a phone keyboard, or they add an AI chatbot on the side of traditional lessons. People building with AI don't need to write code by hand. They need to know what the parts are and how they fit.
4. **AI tutors produce slop.** Learners don't trust AI-generated explanations, and they're right not to when nothing is verified.

## The solution

A Duolingo-style app where:
- **You learn the concepts, not the syntax.** What a server, a database, an API, a commit, and a deploy are, and where each piece of an app lives. You read code only as much as you need to understand what the AI wrote. You never type code.
- **The AI is the exercise.** It builds things (sometimes wrong on purpose), and you catch the mistakes, review its work, direct it with better prompts, and pick the right follow-up when it breaks.
- **The path adapts to you.** A few setup questions decide where you start. Units you already know are offered as quick checks, so experienced builders skip ahead.
- **Every answer is verified** by running the code and checking it against real standards.

## Who it's for

People who build, or want to build, real things with AI. There is no single persona (decided 2026-12-04): the app asks a few setup questions and places each learner on one of three profiles with its own start point (details in `04-curriculum.md`).

- **Starter:** has never shipped anything, may have chatted with an AI, wants to build something. Starts at the beginning.
- **Builder:** uses app builders (Lovable, Bolt, Replit, v0), has a prototype, feels lost when it breaks. Starts at "Anatomy of an app".
- **Shipper:** ships real things with an AI editor or terminal agent, wants to understand databases, security, and shipping. Starts at "Databases" and can quick-check the earlier units.

Also useful for non-technical founders and PMs who direct AI or developers.

**Not for (v1):** people who want to learn a programming language by hand, experienced developers looking for advanced material, interview prep, kids under 13.

## What success looks like for a learner

The promise: **build and ship real things with AI, and understand the parts they are made of.** After the path, a learner can:
1. Explain how an app fits together (UI, backend, server, database, API) and say where a change or a bug lives.
2. Write a clear request (spec) that gets an AI to build the right thing, in small steps.
3. Read just enough of what the AI wrote to follow it, and catch bugs, security holes, and made-up packages in its work.
4. Use Git as save points: commit before the AI changes things, read its diff, undo what it broke.
5. Read an error or a log, and describe a bug so the AI fixes the right thing.
6. Avoid the classic vibe-coding disasters: leaked keys, no permission checks, no input validation, no backups, no version control.
7. Ship it: deploy, set up environments and secrets in production, and know what it costs.

## Competitors (researched November 2026)

| App | What it does | Price signal | How Override differs |
|---|---|---|---|
| **Coddy** | Markets itself as "Duolingo for coding." 18+ languages, AI tutor "Bugsy," prompt engineering, token packs. | Plus/Pro subscriptions, Pro monthly up to $19.99, token packs | Its AI is a helper; Override's AI is the exercise. Coddy has you type code on your phone. Override is tap-first and far cheaper. |
| **Mimo** | Largest coding app, moving toward AI-assisted building and careers. | Pro up to $79.99/year | Mimo teaches writing code. Override teaches the concepts behind what the AI builds, and how to direct and check it. |
| **Sololearn** | Casual coding lessons, AI assistant "Kodie," separate "Learn AI" app for prompting. | Pro/Max tiers | Prompting is separate from coding there. Override combines them. |
| **Brilliant** | Interactive problem solving, "Thinking in Code," strong on understanding over syntax. | Premium subscription | Brilliant teaches CS thinking. Override teaches building with AI tools specifically. |
| **Codecademy** | Web courses, now has an "AI Builder" for working with AI-generated code. | Premium subscription | Desktop-first. Override is mobile-native and bite-sized. |
| **Indie "understand your AI code" tools** | Vibely, vibecheck, UnVibe, redoCebiv | Small, early | They assume developer knowledge. Override starts from zero. |
| **Duolingo** | Has considered coding, launched math, music, chess instead. | n/a | The biggest risk if they ever enter. Move fast. |

## Positioning

**For** people who build (or want to build) with AI **who** feel lost when the code breaks, **Override is** a bite-sized learning app **that** teaches the software concepts behind what the AI builds, and how to direct and check it, starting where you already are. **Unlike** Coddy or Mimo, the AI in Override is the exercise itself, every answer is verified by running real code, and it costs $4.99/month.

## Key selling points (use in marketing)

1. "Build and ship real things with AI, and understand the parts they're made of."
2. "You never type code on your phone." (Tap-first.)
3. "Every answer is run and checked against real standards." (No AI slop.)
4. "Catch the AI's mistakes." (The AI writes buggy code on purpose.)
5. "$4.99/month." (Cheapest serious option.)

## Risks

| Risk | Mitigation |
|---|---|
| Coddy or Mimo copies the exercise types | Move fast, build the verification pipeline (hard to copy), build an audience early with puzzle content |
| Lesson quality is weak, retention suffers | Owner reviews content, verification pipeline, start with one excellent unit |
| AI costs exceed revenue | Pre-generated pools, Spark caps, cheap models, on-device model for free hints |
| Duolingo enters coding | Niche positioning (AI-assisted building), community, speed |
| Low downloads | Marketing starts before launch, see `16-marketing.md` |
