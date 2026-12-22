# Lesson plan (launch units)

> Rewritten 2026-12-21 for the refocus on software engineering (`00-decisions.md`). The data and backend units (s07 to s10) and the computer science units (s11 to s14) came the same day. The 12 AI literacy units (`u01` to `u12`) are in git history and are no longer in the app.

Lesson-by-lesson outline of the 20 launch units, matching what is in `content/`. Unit themes and the lesson recipe come from `04-curriculum.md`. Exercise types and grading tiers come from `05-exercise-types.md`. Payloads and prefixes come from `12-data-models.md`.

## How to read this doc

- One section per unit, in path order. The order comes from each unit's `order` value, not its id, so ids stay put when the path changes.
- Each section has the goal, sources, lesson table, checkpoint, boss level.
- **Step** maps to the lesson's `step` field: **L** learn the idea (`learnIdea`), **D** direct the AI (`directAI`), **C** check the AI (`checkAI`), **F** fix it (`fixFollowUp`).
- **Sequence** is the exercise order, by id prefix. `sd` System Design, `ctx` Pack the Context, `drv` Drive the Agent, `rq` Run the Query, `TC` teach card. The other prefixes are in `12-data-models.md`.
- **(live)** steps call the AI and always carry a saved fallback, used offline, out of Sparks, or past the daily cap.

### Ids

| Thing | Pattern | Example |
|---|---|---|
| Unit | `s01` to `s20` | `s07` |
| Lesson | `<unit>-l<nn>` | `s07-l03` |
| Checkpoint | `<unit>-cp` | `s07-cp` |
| Boss level | `<unit>-boss` | `s07-boss` |
| Exercise | `<prefix>_<unit>_<nnnn>` | `sd_s07_0012` |

The `s` prefix is new on purpose. Old progress is stored by lesson id, so reusing `u01-l01` would have marked new lessons as already done.

### Rules for a new item

1. Follow the lesson recipe in `04-curriculum.md`. A test in the app fails if a lesson drifts from it.
2. The right choice must not be the longest one as a habit. Learners spot that pattern quickly.
3. Every wrong choice says what would really happen, so a miss still teaches.
4. Run `pnpm content verify`, then `pnpm bundle-packs`.

---

## s05: How the web works

- **Goal:** You can follow a request from the browser to the database and back, and say which part owns which job.
- **Sources:** [MDN: Overview of HTTP](https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/Overview), [MDN: What is a domain name?](https://developer.mozilla.org/en-US/docs/Learn_web_development/Howto/Web_mechanics/What_is_a_domain_name), [MDN: HTTP response status codes](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Status), [MDN: HTTP request methods](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Methods), [MDN: Using HTTP cookies](https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/Cookies), [OWASP: Authorization](https://cheatsheetseries.owasp.org/cheatsheets/Authorization_Cheat_Sheet.html), [MDN: CDN](https://developer.mozilla.org/en-US/docs/Glossary/CDN), [MDN: HTTP caching](https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/Caching), [MDN: Cross-Origin Resource Sharing](https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/CORS)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s05-l01 | L | What happens when you open a website | TC, sd×3, drv, sd |
| s05-l02 | C | What a status code tells you | TC, fb, sd, drv×2, sth |
| s05-l03 | L | How a site keeps you logged in | TC, drv, sd, TC, ttp, sd, ctx |
| s05-l04 | L | How a CDN makes a site faster | TC, sd, fb, sd, drv |
| s05-l05 | C | How one site gets data from another | TC, sd, drv, sd, mc |

**Checkpoint s05-cp:** 14 items from this unit's lessons. Pass at 80%.

**Boss s05-boss: Find out why a shop is slow.** 4 steps: TC, sd×2, drv. The first graded step is the free preview.

## s06: APIs and data

- **Goal:** You design endpoints, tables, and queries an agent can build without guessing.
- **Sources:** [MDN: HTTP request methods](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Methods), [MDN: HTTP response status codes](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Status), [PostgreSQL Docs: Constraints](https://www.postgresql.org/docs/current/ddl-constraints.html), [PostgreSQL Docs: Transactions](https://www.postgresql.org/docs/current/tutorial-transactions.html), [PostgreSQL Docs: Indexes](https://www.postgresql.org/docs/current/indexes-intro.html), [OWASP: Authorization](https://cheatsheetseries.owasp.org/cheatsheets/Authorization_Cheat_Sheet.html), [OWASP: SQL Injection Prevention](https://cheatsheetseries.owasp.org/cheatsheets/SQL_Injection_Prevention_Cheat_Sheet.html), [OWASP: Insecure Direct Object Reference Prevention](https://cheatsheetseries.owasp.org/cheatsheets/Insecure_Direct_Object_Reference_Prevention_Cheat_Sheet.html)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s06-l01 | D | Design the front door | TC, drv, fb, ctx, drv |
| s06-l02 | L | A home for the data | TC, sd, ctx, ttp, drv, sd |
| s06-l03 | C | Why is this query slow? | TC, drv, ttl, sd, drv, sth |
| s06-l04 | L | All or nothing | TC, sd, fb, ttp, drv |
| s06-l05 | C | Keep the door locked | TC, drv, ttl, sd, fb, drv |

**Checkpoint s06-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s06-boss: The booking app.** 4 steps: TC, sd, drv, sd. The first graded step is the free preview.

## s15: System design: building blocks

- **Goal:** You place load balancers, caches, replicas, and queues where they solve a real problem, and nowhere else.
- **Sources:** [AWS Docs: What is Elastic Load Balancing?](https://docs.aws.amazon.com/elasticloadbalancing/latest/userguide/what-is-load-balancing.html), [The Twelve-Factor App: Processes](https://12factor.net/processes), [Azure Architecture: Health Endpoint Monitoring pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/health-endpoint-monitoring), [PostgreSQL Docs: High Availability, Load Balancing, and Replication](https://www.postgresql.org/docs/current/high-availability.html), [Azure Architecture: Cache-Aside pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/cache-aside), [MDN: HTTP caching](https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/Caching), [MDN: CDN](https://developer.mozilla.org/en-US/docs/Glossary/CDN), [Anthropic: Building effective agents](https://www.anthropic.com/engineering/building-effective-agents)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s15-l01 | D | One server is not enough | TC, sd×3, drv |
| s15-l02 | D | Servers that forget | TC, sd×2, ttp, drv, tib (live) |
| s15-l03 | D | Do not ask twice | TC, sd×2, ttp, drv |
| s15-l04 | L | Copies of the database | TC, sd×2, drv, mc |
| s15-l05 | F | Pick the right part | TC, sd, drv, ctx, ttp |

**Checkpoint s15-cp:** 14 items from this unit's lessons. Pass at 80%.

**Boss s15-boss: Survive the launch.** 4 steps: TC, sd×2, drv. The first graded step is the free preview.

## s16: System design: when things fail

- **Goal:** You design for the day a part breaks: timeouts, retries, limits, queues, and backups.
- **Sources:** [Azure Architecture: Queue-Based Load Leveling pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/queue-based-load-leveling), [Azure Architecture: Competing Consumers pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/competing-consumers), [MDN Glossary: Idempotent](https://developer.mozilla.org/en-US/docs/Glossary/Idempotent), [Stripe Docs: Idempotent requests](https://docs.stripe.com/api/idempotent_requests), [Stripe Docs: Receive Stripe events in your webhook endpoint](https://docs.stripe.com/webhooks), [Amazon Builders' Library: Timeouts, retries, and backoff with jitter](https://aws.amazon.com/builders-library/timeouts-retries-and-backoff-with-jitter/), [Azure Architecture: Retry pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/retry), [MDN: HTTP response status codes](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Status), [Azure Architecture: Circuit Breaker pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/circuit-breaker), [Azure Architecture: Throttling pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/throttling)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s16-l01 | D | Do it later | TC, sd, ttp, sd, drv |
| s16-l02 | C | Twice is not nice | TC, drv, ttp, sd, po, tib (live) |
| s16-l03 | D | Try again, politely | TC, drv, ttp, fb, sd |
| s16-l04 | C | Know when to give up | TC, sd, drv, sd, mc |
| s16-l05 | D | One greedy caller | TC, sd, ttp, drv, ctx |

**Checkpoint s16-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s16-boss: Black Friday, 00:03.** 4 steps: TC, sd×2, drv. The first graded step is the free preview.

## s10: Backend basics

- **Goal:** You know what a server does with a request: check it, do the work, answer, and leave slow work for later.
- **Sources:** [MDN: Overview of HTTP](https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/Overview), [MDN: HTTP response status codes](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Status), [OWASP: Input Validation](https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html), [OWASP: Password Storage](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html), [OWASP: Session Management](https://cheatsheetseries.owasp.org/cheatsheets/Session_Management_Cheat_Sheet.html), [OWASP: Authentication](https://cheatsheetseries.owasp.org/cheatsheets/Authentication_Cheat_Sheet.html), [Azure Architecture: Queue-Based Load Leveling pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/queue-based-load-leveling), [Azure Architecture: Competing Consumers pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/competing-consumers), [The Twelve-Factor App: Config](https://12factor.net/config), [The Twelve-Factor App: Logs](https://12factor.net/logs), [OWASP: Logging](https://cheatsheetseries.owasp.org/cheatsheets/Logging_Cheat_Sheet.html), [OWASP: Secrets Management](https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html), [PostgreSQL Docs: Constraints](https://www.postgresql.org/docs/current/ddl-constraints.html)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s10-l01 | L | What a server does all day | TC, ord, sd, drv, sd, mc |
| s10-l02 | C | Never trust the input | TC, drv, ttp, ctx, drv, fb |
| s10-l03 | L | Passwords and logins | TC, drv, sd, ttp, drv, sd |
| s10-l04 | D | Do the slow work later | TC, sd, ttp, drv×2, mc |
| s10-l05 | C | Settings and logs | TC, ttl, drv×2, ttp, sd, fb |

**Checkpoint s10-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s10-boss: Launch the ticket shop.** 4 steps: TC, drv, sd, ttl. The first graded step is the free preview.

## s01: Drive a coding agent

- **Goal:** You run a coding agent the way strong engineers do: explore, plan, code, check, commit.
- **Sources:** [Claude Code Docs: Best practices](https://code.claude.com/docs/en/best-practices), [Anthropic: Building effective agents](https://www.anthropic.com/engineering/building-effective-agents), [Claude Code Docs: Common workflows](https://code.claude.com/docs/en/common-workflows), [Claude Docs: Prompting best practices](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices), [Claude Code Docs: Checkpointing](https://code.claude.com/docs/en/checkpointing), [Azure Architecture: Queue-Based Load Leveling pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/queue-based-load-leveling), [Anthropic: Effective harnesses for long-running agents](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s01-l01 | D | Your first session | TC, drv, sd, fb, drv |
| s01-l02 | D | Look before you edit | TC, drv, ttp, ord, drv |
| s01-l03 | D | Give it a finish line | TC, drv, ttp, ctx, drv |
| s01-l04 | F | Steer while it works | TC, drv×2, ttp, fb, drv |
| s01-l05 | F | Drive the whole loop | TC, ord, drv, ctx, mc |

**Checkpoint s01-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s01-boss: Rescue the release.** 4 steps: TC, drv, sd, ctx. The first graded step is the free preview.

## s02: Prompts that ship code

- **Goal:** Your prompts name the files, the pattern to follow, the limits, and how to check the result.
- **Sources:** [Claude Code Docs: Best practices](https://code.claude.com/docs/en/best-practices), [Claude Docs: Prompting best practices](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices), [Claude Code Docs: Common workflows](https://code.claude.com/docs/en/common-workflows)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s02-l01 | D | Name the file, the symptom, the goal | TC, fb, drv, ttp, ctx |
| s02-l02 | D | Say why | TC, drv, ttp, drv, fb, drv |
| s02-l03 | D | Show, do not describe | TC, drv, ctx, ttp, drv |
| s02-l04 | D | Set the edges | TC, drv, ttp, fb, drv×2, sth |
| s02-l05 | F | One prompt, one job | TC, ord, drv, ttp, ctx, drv |

**Checkpoint s02-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s02-boss: The vague ticket.** 4 steps: TC, drv, fb, ctx. The first graded step is the free preview.

## s03: Context: what the AI can see

- **Goal:** You choose what goes in the context window, and you notice when it is full of the wrong things.
- **Sources:** [Anthropic: Effective context engineering for AI agents](https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents), [Anthropic: Effective harnesses for long-running agents](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents), [Claude Code Docs: Best practices](https://code.claude.com/docs/en/best-practices), [Claude Code Docs: Manage costs](https://code.claude.com/docs/en/costs), [Claude Code Docs: Connect to tools via MCP](https://code.claude.com/docs/en/mcp), [Claude Docs: Prompting best practices](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices), [Claude Code Docs: Create custom subagents](https://code.claude.com/docs/en/sub-agents), [Azure Architecture: Retry pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/retry)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s03-l01 | L | It only sees what is in the window | TC, ctx, sd, ttp, drv |
| s03-l02 | L | More is not better | TC, drv, ctx, drv, mc, tib (live) |
| s03-l03 | D | Let it fetch | TC, drv, sd, ttp, ctx, drv |
| s03-l04 | F | Keep it alive on long jobs | TC, drv, ord, ctx, drv |
| s03-l05 | D | Send a scout | TC, sd, drv, ttp, mc, drv |

**Checkpoint s03-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s03-boss: The 40-file mystery.** 4 steps: TC, drv, ctx, sd. The first graded step is the free preview.

## s04: CLAUDE.md and memory files

- **Goal:** You write a short project memory file that changes how the agent works, and you keep it healthy.
- **Sources:** [Claude Code Docs: How Claude remembers your project](https://code.claude.com/docs/en/memory), [Claude Code Docs: Best practices](https://code.claude.com/docs/en/best-practices), [Claude Code Docs: Extend Claude with skills](https://code.claude.com/docs/en/skills), [Claude Code Docs: Automate actions with hooks](https://code.claude.com/docs/en/hooks-guide), [Claude Code Docs: Configure permissions](https://code.claude.com/docs/en/permissions), [OWASP: Secrets Management](https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s04-l01 | D | Write it down once | TC, drv, ctx, ttp, fb |
| s04-l02 | F | Cut it down | TC, ctx, drv, ttp, ctx |
| s04-l03 | L | The right place | TC, drv, sd×3, mc |
| s04-l04 | C | A note is not a lock | TC, drv, sd, ttp, drv |
| s04-l05 | L | Let it take notes | TC, drv, sd, drv, ttp, mc |

**Checkpoint s04-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s04-boss: Adopt a messy project.** 4 steps: TC, ctx, drv, mc. The first graded step is the free preview.

## s14: Git and shipping

- **Goal:** You save, branch, merge, check, release, and take back changes, also when agents write them.
- **Sources:** [Pro Git](https://git-scm.com/book/en/v2), [Pro Git: Undoing Things](https://git-scm.com/book/en/v2/Git-Basics-Undoing-Things), [OWASP: Secrets Management](https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html), [GitHub Docs: Reverting a pull request](https://docs.github.com/en/pull-requests/how-tos/merge-and-close-pull-requests/reverting-a-pull-request), [Pro Git: Basic Branching and Merging](https://git-scm.com/book/en/v2/Git-Branching-Basic-Branching-and-Merging), [GitHub Docs: GitHub flow](https://docs.github.com/en/get-started/using-github/github-flow), [GitHub Docs: Merge conflicts](https://docs.github.com/en/pull-requests/reference/merge-conflicts), [Claude Code Docs: Run parallel sessions with worktrees](https://code.claude.com/docs/en/worktrees), [GitHub Docs: About protected branches](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches), [Google SRE Workbook: Canarying Releases](https://sre.google/workbook/canarying-releases/), [Google SRE Book: Release Engineering](https://sre.google/sre-book/release-engineering/), [Martin Fowler: Parallel Change](https://martinfowler.com/bliki/ParallelChange.html)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s14-l01 | L | Save points | TC, drv, ttp, ttl, drv×2 |
| s14-l02 | D | Work on a branch | TC, ord, drv, sd, drv, mc |
| s14-l03 | F | When two changes meet | TC, ttl, drv, sd, drv×2 |
| s14-l04 | C | Robots that check | TC, sd, drv×2, ord, sd |
| s14-l05 | D | Ship it, and take it back | TC, drv×2, ttl, sd, drv |

**Checkpoint s14-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s14-boss: The Thursday release.** 4 steps: TC, drv, sd, ord. The first graded step is the free preview.

## s17: Make it prove it

- **Goal:** You make the agent prove its work with tests, logs, and evidence before you accept it.
- **Sources:** [Claude Code Docs: Best practices](https://code.claude.com/docs/en/best-practices), [Claude Docs: Prompting best practices](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices), [Anthropic: Effective harnesses for long-running agents](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents), [Claude Code Docs: Create custom subagents](https://code.claude.com/docs/en/sub-agents), [Claude Code Docs: Automate actions with hooks](https://code.claude.com/docs/en/hooks-guide)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s17-l01 | D | Test first, then fix | TC, drv, po, ttp, ctx |
| s17-l02 | C | Done means shown | TC, drv, ttp, sd, drv, sth |
| s17-l03 | F | Hunt the bug | TC, ord, drv, ttl, drv, ctx |
| s17-l04 | C | Do not let it grade itself | TC, sd, drv, fb, drv |
| s17-l05 | D | A check that never sleeps | TC, sd, drv, ord, drv |

**Checkpoint s17-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s17-boss: Ship it or stop it?.** 4 steps: TC, drv, sd, ctx. The first graded step is the free preview.

## s18: Review AI code and keep it safe

- **Goal:** You review a diff for bugs and security holes, and you limit what an agent can touch.
- **Sources:** [OWASP: Secure Code Review](https://cheatsheetseries.owasp.org/cheatsheets/Secure_Code_Review_Cheat_Sheet.html), [Claude Code Docs: Best practices](https://code.claude.com/docs/en/best-practices), [OWASP: Secrets Management](https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html), [The Twelve-Factor App: Config](https://12factor.net/config), [OWASP: LLM Prompt Injection Prevention](https://cheatsheetseries.owasp.org/cheatsheets/LLM_Prompt_Injection_Prevention_Cheat_Sheet.html), [Claude Code Docs: Security](https://code.claude.com/docs/en/security), [Claude Code Docs: Configure permissions](https://code.claude.com/docs/en/permissions), [OWASP: Authorization](https://cheatsheetseries.owasp.org/cheatsheets/Authorization_Cheat_Sheet.html)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s18-l01 | C | Read a change in the right order | TC, ord, drv, ttl, ttp, sd, drv |
| s18-l02 | C | Secrets stay secret | TC, ttl, sd, drv×2, fb |
| s18-l03 | C | When the text gives orders | TC, drv, sd×2, ttp, drv, tib (live) |
| s18-l04 | D | Lock before you leave | TC, ttp, sd, drv×2 |
| s18-l05 | C | Is that package real? | TC, drv, ttp, drv, sd, sth |

**Checkpoint s18-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s18-boss: The Friday review.** 4 steps: TC, drv, sd, mc. The first graded step is the free preview.

## s19: Agents and tools at scale

- **Goal:** You know when to add tools, skills, hooks, and more agents, and when one agent is enough.
- **Sources:** [Claude Code Docs: Connect to tools via MCP](https://code.claude.com/docs/en/mcp), [Claude Code Docs: Best practices](https://code.claude.com/docs/en/best-practices), [Anthropic: Building effective agents](https://www.anthropic.com/engineering/building-effective-agents), [Anthropic: Effective context engineering for AI agents](https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents), [Claude Code Docs: Extend Claude with skills](https://code.claude.com/docs/en/skills), [Claude Code Docs: How Claude remembers your project](https://code.claude.com/docs/en/memory), [Claude Code Docs: Automate actions with hooks](https://code.claude.com/docs/en/hooks-guide), [Claude Code Docs: Create custom subagents](https://code.claude.com/docs/en/sub-agents), [Claude Code Docs: Manage costs](https://code.claude.com/docs/en/costs), [Claude Code Docs: Run parallel sessions with worktrees](https://code.claude.com/docs/en/worktrees), [Anthropic: Effective harnesses for long-running agents](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents), [Claude Code Docs: Configure permissions](https://code.claude.com/docs/en/permissions), [Claude Docs: Prompting best practices](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s19-l01 | D | Hands for your agent | TC, sd, ttp, drv×2 |
| s19-l02 | D | Teach it a procedure | TC, drv, ctx, sd×2 |
| s19-l03 | D | Many hands | TC, sd, ttp, ctx, drv, sth |
| s19-l04 | D | Side by side | TC, drv, sd, ttp, drv |
| s19-l05 | F | Let it run without you | TC, ctx, sd, drv, ord, mc |

**Checkpoint s19-cp:** 14 items from this unit's lessons. Pass at 80%.

**Boss s19-boss: Run the night shift.** 4 steps: TC, sd, drv, mc. The first graded step is the free preview.

## s20: Design real systems with AI

- **Goal:** You take a product idea from requirements to a running, reviewable design with an agent.
- **Sources:** [Azure Architecture: Cache-Aside pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/cache-aside), [Azure Architecture: Queue-Based Load Leveling pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/queue-based-load-leveling), [AWS Docs: What is Elastic Load Balancing?](https://docs.aws.amazon.com/elasticloadbalancing/latest/userguide/what-is-load-balancing.html), [PostgreSQL Docs: Indexes](https://www.postgresql.org/docs/current/indexes-intro.html), [PostgreSQL Docs: Constraints](https://www.postgresql.org/docs/current/ddl-constraints.html), [MDN: Overview of HTTP](https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/Overview), [MDN Glossary: Idempotent](https://developer.mozilla.org/en-US/docs/Glossary/Idempotent), [Azure Architecture: Valet Key pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/valet-key), [MDN: CDN](https://developer.mozilla.org/en-US/docs/Glossary/CDN), [Anthropic: Building effective agents](https://www.anthropic.com/engineering/building-effective-agents), [OWASP: LLM Prompt Injection Prevention](https://cheatsheetseries.owasp.org/cheatsheets/LLM_Prompt_Injection_Prevention_Cheat_Sheet.html), [Azure Architecture: Throttling pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/throttling), [Azure Architecture: Circuit Breaker pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/circuit-breaker), [Azure Architecture: Health Endpoint Monitoring pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/health-endpoint-monitoring), [Claude Code Docs: Best practices](https://code.claude.com/docs/en/best-practices)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s20-l01 | D | Design a link shortener | TC, ctx, sd×2, drv |
| s20-l02 | D | Design a chat app | TC, sd, drv, sd, ttp, drv |
| s20-l03 | D | Design photo upload | TC, sd×2, drv, ttp, sd |
| s20-l04 | D | Design an AI feature | TC, sd, drv, sd, ord, drv, tib (live) |
| s20-l05 | F | Change a system that is running | TC, drv, ord, sd, drv |

**Checkpoint s20-cp:** 14 items from this unit's lessons. Pass at 80%.

**Boss s20-boss: The interview.** 4 steps: TC, ctx, sd, drv. The first graded step is the free preview.

## s07: Ask questions with SQL

- **Goal:** You read and write the everyday SQL queries, and you spot a wrong one before it runs.
- **Sources:** [PostgreSQL Docs: Querying a Table](https://www.postgresql.org/docs/current/tutorial-select.html), [PostgreSQL Docs: Sorting Rows](https://www.postgresql.org/docs/current/queries-order.html), [PostgreSQL Docs: LIMIT and OFFSET](https://www.postgresql.org/docs/current/queries-limit.html), [PostgreSQL Docs: Aggregate Functions](https://www.postgresql.org/docs/current/tutorial-agg.html), [PostgreSQL Docs: Joins Between Tables](https://www.postgresql.org/docs/current/tutorial-join.html), [PostgreSQL Docs: Comparison Functions and Operators](https://www.postgresql.org/docs/current/functions-comparison.html), [PostgreSQL Docs: Deleting Data](https://www.postgresql.org/docs/current/dml-delete.html)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s07-l01 | L | Pick columns and rows | TC, rq×2, fb, drv, rq |
| s07-l02 | L | Sort it and take the top | TC, rq×2, mc, drv, ord, drv |
| s07-l03 | L | Count, sum, and group | TC, rq×3, fb, drv, ttp |
| s07-l04 | L | Join two tables | TC, rq×3, drv, ttl |
| s07-l05 | C | Check the agent's SQL | TC, rq, drv, rq, ttl, ctx |

**Checkpoint s07-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s07-boss: The Monday report.** 4 steps: TC, rq, drv, rq. The first graded step is the free preview.

## s08: Design a database

- **Goal:** You turn an idea into tables with keys, links, and rules, and you change them while the app is live.
- **Sources:** [Microsoft Learn: Database normalization description](https://learn.microsoft.com/en-us/troubleshoot/office/access/database-normalization-description), [PostgreSQL Docs: Constraints](https://www.postgresql.org/docs/current/ddl-constraints.html), [PostgreSQL Docs: Numeric Types](https://www.postgresql.org/docs/current/datatype-numeric.html), [PostgreSQL Docs: Foreign Keys](https://www.postgresql.org/docs/current/tutorial-fk.html), [PostgreSQL Docs: Joins Between Tables](https://www.postgresql.org/docs/current/tutorial-join.html), [PostgreSQL Docs: Modifying Tables](https://www.postgresql.org/docs/current/ddl-alter.html), [Martin Fowler: Parallel Change](https://martinfowler.com/bliki/ParallelChange.html)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s08-l01 | D | From an idea to tables | TC, ctx, drv, ttp, drv, mc |
| s08-l02 | D | Connect the tables | TC, sd×2, rq, drv, fb |
| s08-l03 | F | Say it once | TC, sd, ctx, rq, drv, mc |
| s08-l04 | D | Let the database say no | TC, sd, fb, drv, ttp, drv |
| s08-l05 | F | Change it without breaking it | TC, ord, drv, sd, drv, sd |

**Checkpoint s08-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s08-boss: The clinic.** 4 steps: TC, ctx, sd, drv. The first graded step is the free preview.

## s09: Fast and safe data

- **Goal:** You find out why a query is slow, fix it with proof, and keep data correct when many people use it at once.
- **Sources:** [PostgreSQL Docs: Indexes](https://www.postgresql.org/docs/current/indexes-intro.html), [PostgreSQL Docs: Multicolumn Indexes](https://www.postgresql.org/docs/current/indexes-multicolumn.html), [PostgreSQL Docs: Using EXPLAIN](https://www.postgresql.org/docs/current/using-explain.html), [Django Docs: Database access optimization](https://docs.djangoproject.com/en/6.0/topics/db/optimization/), [PostgreSQL Docs: Joins Between Tables](https://www.postgresql.org/docs/current/tutorial-join.html), [PostgreSQL Docs: Transactions](https://www.postgresql.org/docs/current/tutorial-transactions.html), [PostgreSQL Docs: Explicit Locking](https://www.postgresql.org/docs/current/explicit-locking.html), [PostgreSQL Docs: Querying a Table](https://www.postgresql.org/docs/current/tutorial-select.html), [OWASP: SQL Injection Prevention](https://cheatsheetseries.owasp.org/cheatsheets/SQL_Injection_Prevention_Cheat_Sheet.html), [OWASP: Secrets Management](https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html), [PostgreSQL Docs: High Availability, Load Balancing, and Replication](https://www.postgresql.org/docs/current/high-availability.html)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s09-l01 | D | Pick the right index | TC, drv, ttp, ctx, drv, mc |
| s09-l02 | C | Ask the database why | TC, drv, ttl, sd, drv, fb |
| s09-l03 | F | 100 questions instead of 1 | TC, ttl, rq, drv, sd, fb |
| s09-l04 | C | Two people, one row | TC, drv, rq, ord, drv, sd |
| s09-l05 | C | Keep the data safe | TC, rq, ttl, drv, sd, drv |

**Checkpoint s09-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s09-boss: Sale day.** 4 steps: TC, drv, ttl, sd. The first graded step is the free preview.

## s11: Data structures

- **Goal:** You pick the right shape for your data: a list, a map, a set, a stack, a queue, a tree, or a graph.
- **Sources:** [MDN: Indexed collections](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Guide/Indexed_collections), [NIST: Dictionary of Algorithms and Data Structures](https://xlinux.nist.gov/dads/), [MDN: Keyed collections](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Guide/Keyed_collections), [MIT 6.006: Hashing](https://ocw.mit.edu/courses/6-006-introduction-to-algorithms-spring-2020/resources/mit6_006s20_lec4/), [MDN: JavaScript execution model](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Execution_model), [MIT 6.006: Binary Trees](https://ocw.mit.edu/courses/6-006-introduction-to-algorithms-spring-2020/resources/mit6_006s20_lec6/), [MIT 6.006: Breadth-First Search](https://ocw.mit.edu/courses/6-006-introduction-to-algorithms-spring-2020/resources/mit6_006s20_lec9/), [MIT 6.006: Introduction to Algorithms, lecture notes](https://ocw.mit.edu/courses/6-006-introduction-to-algorithms-spring-2020/pages/lecture-notes/)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s11-l01 | L | Lists | TC, po, drv, sd, ttl, drv |
| s11-l02 | L | Hash maps and sets | TC, drv, po, sd, fb, drv |
| s11-l03 | L | Stacks and queues | TC, ttp, sd, drv, po, drv |
| s11-l04 | L | Trees | TC, sd×2, drv, ttp, drv |
| s11-l05 | D | Graphs | TC, sd×2, drv, mc, drv |

**Checkpoint s11-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s11-boss: The music app.** 4 steps: TC, drv, sd, drv. The first graded step is the free preview.

## s12: Algorithms and speed

- **Goal:** You see when code gets slow with more data, and you know the usual ways to make it fast.
- **Sources:** [MIT 6.006: Introduction to Algorithms, lecture notes](https://ocw.mit.edu/courses/6-006-introduction-to-algorithms-spring-2020/pages/lecture-notes/), [NIST: Dictionary of Algorithms and Data Structures](https://xlinux.nist.gov/dads/), [NIST: Binary search](https://xlinux.nist.gov/dads/HTML/binarySearch.html), [MDN: Array sort](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Array/sort), [PostgreSQL Docs: Indexes](https://www.postgresql.org/docs/current/indexes-intro.html), [MIT 6.006: Binary Trees](https://ocw.mit.edu/courses/6-006-introduction-to-algorithms-spring-2020/resources/mit6_006s20_lec6/), [NIST: Memoization](https://xlinux.nist.gov/dads/HTML/memoize.html), [MDN: Keyed collections](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Guide/Keyed_collections)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s12-l01 | L | Count the steps | TC, mc, ttl, drv, po, drv |
| s12-l02 | L | Cut it in half | TC, sd, drv, mc, drv, fb |
| s12-l03 | D | Put it in order | TC, po, drv, fb, drv, sd, drv |
| s12-l04 | L | A function that calls itself | TC, po, ttl, sd, drv×2 |
| s12-l05 | F | Do not work twice | TC, po, ttl, drv, ttp, drv |

**Checkpoint s12-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s12-boss: The slow import.** 4 steps: TC, drv, mc, sd. The first graded step is the free preview.

## s13: How programs run

- **Goal:** You understand memory, numbers, waiting, threads, and races well enough to explain strange bugs.
- **Sources:** [MDN: JavaScript data types and data structures](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Guide/Data_structures), [MDN: Memory management](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Guide/Memory_management), [MDN: Number](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Number), [MDN: Numbers and strings](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Guide/Numbers_and_strings), [MDN: JavaScript execution model](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Execution_model), [MDN: Promise.all](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Promise/all), [The Twelve-Factor App: Processes](https://12factor.net/processes), [Azure Architecture: Competing Consumers pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/competing-consumers), [PostgreSQL Docs: Explicit Locking](https://www.postgresql.org/docs/current/explicit-locking.html), [Stripe Docs: Idempotent requests](https://docs.stripe.com/api/idempotent_requests)

| Id | Step | Title | Sequence |
|---|---|---|---|
| s13-l01 | L | What is in memory | TC, po, drv, ttl, sd, drv |
| s13-l02 | L | Numbers and text | TC, po, drv, ttp, ttl, drv |
| s13-l03 | L | Waiting without standing still | TC, ttl, drv, ord, sd, drv |
| s13-l04 | L | Many things at once | TC, drv, sd, mc, drv, sd |
| s13-l05 | C | Race conditions | TC, ord, drv, sd, drv×2 |

**Checkpoint s13-cp:** 15 items from this unit's lessons. Pass at 80%.

**Boss s13-boss: The photo app.** 4 steps: TC, drv, ttl, sd. The first graded step is the free preview.
