# Override

> Working name. The name is not final and is designed to be easy to change. See [docs/02-brand.md](docs/02-brand.md).

**Override is a native iOS app that teaches software engineering with AI: drive a coding agent, write prompts that ship code, manage context and memory files, and design systems that hold up.**

It works like Duolingo: short daily lessons, streaks, and XP. Instead of reading about it, learners do it: drop a cache into an architecture and watch the request travel through, pack a context window without overflowing it, and steer an agent that is about to edit the wrong file.

The AI is not a chatbot on the side. **The AI is the exercise.** It works fast and is sometimes wrong. Your job is to direct it, design for it, and check it.

## Why this exists

AI writes a lot of code now. What it doesn't do is decide what to build, how the parts fit, what to tell the agent, and whether the result is right. Those are engineering skills, and most people building with AI were never taught them. They write one-line prompts, let the context fill with junk, accept code they can't judge, and end up with an app that falls over with its first real users.

Courses teach this with long videos. Override teaches it by doing it, a few minutes at a time, and **every answer has a fixed, checkable key** tied to a published guide or doc.

## The pitch

> Learn to build real software with AI in five minutes a day. $4.99/month.

## Core principles

1. **Played, not read.** Tap, drag, and operate. Typing is for short prompts only.
2. **The AI is the exercise.** Direct it, predict it, check it, catch it making things up.
3. **Checkable answers, always.** Answer keys come from cited guides and docs, executed code, recorded runs of real models, or fixed rubrics. A live AI response never decides alone whether a learner is right.
4. **Durable skills over tricks.** Context, planning, architecture, and verification matter with every coding agent. Shortcuts and magic phrases don't.
5. **Cheap to run, cheap to buy.** Most AI content is pre-generated and recorded in batches. Live AI calls are small, structured, and capped.
6. **Beautiful, native, accessible.** 100% SwiftUI.

## Documentation map

Read in order if you are new to the project.

| Doc | What it covers |
|---|---|
| [CLAUDE.md](CLAUDE.md) | Instructions for Claude Code: how to build this repo, conventions, rules |
| [docs/00-decisions.md](docs/00-decisions.md) | Decisions made so far and open questions (new ones in [docs/decisions/open/](docs/decisions/open/README.md)) |
| [docs/01-product-vision.md](docs/01-product-vision.md) | What Override is, who it is for, competitors, positioning |
| [docs/02-brand.md](docs/02-brand.md) | Name, the AI's voice, copy, how to rename |
| [docs/03-features.md](docs/03-features.md) | Full feature list, MVP vs later |
| [docs/04-curriculum.md](docs/04-curriculum.md) | Tracks, units, lesson structure, standards |
| [docs/05-exercise-types.md](docs/05-exercise-types.md) | Every exercise type: interaction, data, grading |
| [docs/06-ai-system.md](docs/06-ai-system.md) | How AI is used, models, prompts, costs, Sparks, safety |
| [docs/07-content-pipeline.md](docs/07-content-pipeline.md) | Generating and verifying content so it is never AI slop (not yet updated for the pivot) |
| [docs/08-monetization.md](docs/08-monetization.md) | Free vs paid, pricing, trial, lifetime, Sparks, referrals |
| [docs/09-architecture.md](docs/09-architecture.md) | System architecture, stack, services |
| [docs/10-ios-app.md](docs/10-ios-app.md) | SwiftUI app structure, screens, navigation, platform features |
| [docs/11-design.md](docs/11-design.md) | Visual design, code presentation, motion, accessibility |
| [docs/12-data-models.md](docs/12-data-models.md) | Data models and JSON schemas |
| [docs/13-backend-api.md](docs/13-backend-api.md) | Backend API endpoints |
| [docs/14-gamification.md](docs/14-gamification.md) | Streaks, XP, hearts, leagues, Daily Bug |
| [docs/15-roadmap.md](docs/15-roadmap.md) | Phases, milestones, validation, launch, metrics |
| [docs/16-marketing.md](docs/16-marketing.md) | Faceless puzzle videos, launch plan, growth |
| [docs/17-operations.md](docs/17-operations.md) | Hosting, owner's server, analytics events, privacy, CI, backups, launch checklist |
| [docs/18-lesson-plan.md](docs/18-lesson-plan.md) | Lesson-by-lesson plan for the 20 launch units (goals, sources, and exercise sequences) |
| [docs/19-screens.md](docs/19-screens.md) | Screen-by-screen spec: layout, states, copy, events, accessibility |
| [docs/20-app-store-submission.md](docs/20-app-store-submission.md) | App Privacy labels, age rating answers, App Review notes |
| [docs/21-owner-setup.md](docs/21-owner-setup.md) | Owner checklist: accounts, keys, and secrets that switch each feature on |
| [docs/22-lesson-pool.md](docs/22-lesson-pool.md) | The lesson pool: 44 more units by topic, with levels, needs, and lesson plans |
| [docs/23-writing-guide.md](docs/23-writing-guide.md) | How lesson text should sound and explain, with before and after examples |
| [docs/tester/test-plan.md](docs/tester/test-plan.md) | How the owner runs the app, Debug tester tools, what to check before launch, how to log feedback |
| [reference/lessons.ts](reference/lessons.ts) | Early sketch of the AI lesson backend (reference only) |

## Repo layout (target)

```
override/
├── README.md
├── CLAUDE.md
├── docs/                 # Product and engineering documentation (this is the source of truth)
├── reference/            # Sketches and prototypes, not production code
├── ios/                  # SwiftUI app (Xcode project)
├── backend/              # Supabase project: SQL migrations + Edge Functions (TypeScript)
├── pipeline/             # Content generation + verification scripts (TypeScript, runs on the owner's server)
├── server/               # Docker Compose for the owner's server (tunnel, website, waitlist, review tool, backups)
├── web/                  # Static website: landing, waitlist, privacy, terms, support
└── content/              # Authored curriculum (JSON), reviewed in git
```

## Status

Pre-build. Documentation only. Build with Claude Code following [CLAUDE.md](CLAUDE.md) and [docs/15-roadmap.md](docs/15-roadmap.md).

Built by Nullstack.
