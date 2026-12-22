# Lesson pool

> **Direction (Aydin, 2026-12-22):** hundreds of approved lesson modules, grouped into categories. Each learner gets their own plan drawn from the pool, can adjust it, and can ask an AI to change it. How plans are built: `04-curriculum.md`, Tailored plans.

The 20 launch units (`s01` to `s20`, 100 lessons) are in `18-lesson-plan.md`. This page lists the 44 units that grow the pool to 64 units and 320 lessons. The topics come from what working engineers teach in public (including the topics of 459 videos by Arjay McCandless), checked against what the launch units already cover. Wording, examples, and exercises are our own, and every claim links to a source.

## Rules for the pool

- A unit is 5 lessons, a checkpoint, and a boss level, and follows the lesson recipe in `04-curriculum.md`.
- A unit stands on its own except for what its **Needs** column names. It never says "as you saw in the last unit".
- Levels per lesson: 1 is the basic idea and its words, 2 is everyday use, 3 is the deep or tricky part. They live in `content/plans.json`.
- A unit joins the app only after its answers pass the pipeline checks and its claims pass the fact check.
- A unit is in the app when it has a file in `content/units/`. All 44 were added on 2026-12-22 (issue #378).
- Ids never change. New units get the next free id.

## Topics

| Topic | What it covers | Units |
|---|---|---|
| `systemDesign` | Growing, estimating, caching, events, splitting data, worked designs | s15, s16, s20, s21 to s31 |
| `data` | SQL, tables, choosing and running databases, search | s07 to s09, s32 to s34 |
| `web` | How the web works, APIs, connections, live updates, pages | s05, s06, s10, s35 to s38 |
| `operations` | Putting software online and keeping it healthy | s39 to s45 |
| `security` | Launch checks, logins, attacks, abuse | s46 to s49 |
| `agents` | Building software with coding agents | s01 to s04, s17 to s19, s50 to s56 |
| `aiFeatures` | Building features that use a model | s57 to s62 |
| `computerScience` | Data structures, algorithms, how programs run, first steps in code | s11 to s13, s63, s64 |
| `git` | Saving, sharing, and shipping changes | s14 |

## Units

### s21: Grow a system step by step

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 42.
- **After it you can:** say what breaks next as an app grows, and add one part at a time.

1. How far one server gets you: why starting on a single server is right, and what shares it
2. Why the database gets its own server: two programs fighting for memory and CPU, separate scaling, private network
3. How to find the bottleneck: read CPU, memory, connections, queue length and pick the bottleneck before adding anything
4. How to choose the next part to add: load balancer, cache, CDN, queue, replica, each matched to one symptom
5. Bigger server or more servers?: vertical and horizontal scaling, limits and cost of each

Boss level: A recipe app gets shared on TV: three stages of growth.

### s22: Do the math first

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 44.
- **After it you can:** turn "a lot of users" into requests per second, servers, and storage.

1. Users into requests: daily users times actions divided by 86,400, rounding to 100,000
2. How to plan for the busiest hour: average against peak, and why
3. How many servers: measured capacity, headroom, one spare
4. How much storage: writes times size times days times copies
5. Why the average hides slow requests: percentiles p50 p95 p99, why averages hide pain, throughput against latency

Boss level: Size a photo diary app before launch.

### s23: Caching in depth

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 46.
- **After it you can:** choose what to cache, where, for how long, and what happens when it goes stale.

1. Where copies can live: browser, CDN, server memory, shared cache
2. How to replace an old copy in a cache: expiry, deleting on write, versioned names
3. Who writes the copy: cache-aside, write-through, write-behind and what each risks
4. How to prevent a cache stampede: stampede, single flight, spread-out expiry
5. What to do about a very popular key: hot keys, local copies, what never to cache (private data in shared caches)

Boss level: A sports site during the final.

### s24: Events and queues in depth

- **Topic:** `systemDesign`. **Needs:** s16. **Default order:** 210.
- **After it you can:** connect parts with events without losing or repeating work.

1. How publish and subscribe works: publish and subscribe against calling each service
2. Queue or event log?: queue against event log, replay, consumer position
3. How to keep messages in the right order: partition by key, why global order is costly
4. What to do with a message that always fails: poison messages, dead letter queues, alerts
5. How to save data and send an event together: the dual write problem and the outbox pattern

Boss level: An online shop's order events.

### s25: Copies, splits, and agreement

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 220.
- **After it you can:** split and copy data, and know what a reader may see.

1. Why a database copy can show old data: strong and eventual consistency, read your own write
2. How sharding splits a database: sharding, choosing the key
3. What to do when one shard is too busy: hot partitions and fixing the key
4. How to create ids on many machines: random ids, time-ordered ids, ranges
5. What happens when the main database fails: failover, lost last writes, two leaders

Boss level: A messaging app outgrows one database.

### s26: One app or many services

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 230.
- **After it you can:** decide when to split an app, and split it safely.

1. Why one app is a good start: monolith strengths, modules
2. What changes when you split an app: network calls, partial failure, deploys, debugging
3. How to decide where to split an app: ownership of data, no shared tables
4. What an API gateway does: API gateway against load balancer, what belongs there
5. How to replace an old app step by step: strangler fig, routing, old and new side by side

Boss level: A shop wants to split out payments.

### s27: Designs: money and limits

- **Topic:** `systemDesign`. **Needs:** s16. **Default order:** 240.
- **After it you can:** design features where a mistake costs money.

1. Rate limiter: token bucket, shared counter, 429 and Retry-After
2. How to design a payment: states, idempotency key, webhook confirms, reconcile
3. Sell the last ticket: holds with expiry, no double selling
4. A waiting room: queue at the door, fair order, protect the shop
5. Undo money: refunds, ledgers that only add rows

Boss level: Concert ticket sale from click to refund.

### s28: Designs: feeds and messages

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 250.
- **After it you can:** design feeds, notifications, and chat extras.

1. Build the feed when writing or reading: fan-out on write or read
2. The account with 50 million followers: mixed approach
3. Someone is typing: short-lived signals that never touch the database
4. How to design notifications: user settings, queue, provider, duplicates
5. How to delete a post everywhere: soft delete, copies, caches, delayed cleanup

Boss level: A photo app's home feed.

### s29: Designs: files and video

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 260.
- **After it you can:** design storage, sync, and video delivery.

1. How to store files and their details: object storage and a row of facts in the database
2. Big uploads: chunks, resume, checksum
3. How to keep a file the same on two devices: versions, changed parts, conflicts
4. Play video on a bad connection: several qualities, segments, CDN
5. Work offline first: local save, sync later, conflict rules

Boss level: A cloud drive for students.

### s30: Designs: search and places

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 270.
- **After it you can:** design suggestions, nearby search, and matching.

1. How to suggest results while someone types: prefixes, precomputed top results, debounce
2. What is near me: grid cells, geohash, checking neighbours
3. How to find duplicates: exact hash against near-duplicate fingerprints
4. How a web crawler works: crawler queue, robots.txt, per-site limits, seen set
5. Is it probably in the set: bloom filters, false positives

Boss level: A food finder app.

### s31: Designs: live and shared

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 280.
- **After it you can:** design games, shared documents, and calls.

1. Why the server decides in online games: authoritative server, never trust the client's result
2. How two people can edit one document: merging edits, operations, last write wins loses text
3. How to send many small updates: tick rate, sending only changes, nearby players only
4. How calls and live streams work: peer to peer, relay server, why UDP
5. How to reconnect a player: reconnect, missed events, snapshots

Boss level: Design a live quiz game.

### s32: Choose a database

- **Topic:** `data`. **Needs:** s08. **Default order:** 290.
- **After it you can:** match a database type to how the data is read and written.

1. Why most apps start with tables: why it fits most apps
2. When to use a key-value store: key-value stores, sessions, what you give up
3. When to use a document or wide-row store: shape, access pattern first
4. Connections as data: graph databases, when joins get deep
5. When to use more than one database: cost of each extra system, analytics copies

Boss level: Pick storage for a fitness app.

### s33: Search that works

- **Topic:** `data`. **Needs:** s08. **Default order:** 300.
- **After it you can:** build search that finds the right thing fast.

1. Why LIKE isn't enough for search: scanning, inverted index
2. How search handles different spellings: lowercasing, stemming, typos
3. How search puts the best match first: ranking, rare words, boosts
4. How search by meaning works: embeddings and vector search, nearest neighbours
5. How to keep a search index up to date: index as a copy, rebuild, mixing keyword and meaning

Boss level: Fix the search of a help center.

### s34: Run a database for real

- **Topic:** `data`. **Needs:** s09. **Default order:** 310.
- **After it you can:** keep a live database fast, safe, and recoverable.

1. Why apps share database connections: pooling, limits
2. How to plan and test backups: restore tests, how much you may lose, how long it takes
3. How to find out why a database is slow: slow query log, active queries, missing index, locks
4. Change a big table while it is used: lock time, small batches, add then fill
5. How to stop people overwriting each other: optimistic locking with a version number

Boss level: The database is slow on Fix the database of a gym app.

### s35: Names, locks, and connections

- **Topic:** `web`. **Needs:** s05. **Default order:** 320.
- **After it you can:** follow a connection from the name to the encrypted page.

1. How DNS records work: DNS records, TTL, why changes take time
2. What HTTPS protects: HTTPS, certificates, what it does not promise
3. TCP or UDP?: TCP and UDP
4. What ports and firewalls do: ports, firewall, localhost
5. What proxies and VPNs do: forward and reverse proxy, VPN

Boss level: Point a new domain at your app.

### s36: Live updates

- **Topic:** `web`. **Needs:** s06. **Default order:** 330.
- **After it you can:** choose how news reaches the browser.

1. How a page asks for news with polling: polling, long polling, cost
2. How a server can send news by itself: server-sent events against WebSockets
3. Keep a million lines open: connections hold state, publish between servers
4. What a webhook is: webhooks, signatures, answer fast
5. What to do when a connection breaks: heartbeats, reconnect with backoff, last event id

Boss level: Design a live delivery tracker.

### s37: API design in depth

- **Topic:** `web`. **Needs:** s06. **Default order:** 340.
- **After it you can:** design an API that others can use and you can change.

1. REST, GraphQL, or gRPC?: fit each to a job
2. How to send a long list in pages: offset against cursor
3. How to change an API without breaking apps: adding is safe, removing is not, versions
4. How to write a helpful error: status, code, message, request id
5. Why is this call slow: one call or fifty, payload size, timing breakdown

Boss level: Design a public API for bike rental.

### s38: How pages get built

- **Topic:** `web`. **Needs:** s05. **Default order:** 350.
- **After it you can:** pick where a page is made and make it feel fast.

1. Built on the server or in the browser: SSR, CSR, static
2. What makes a page slow to appear: images, scripts, fonts
3. Feel fast: skeletons, optimistic updates, loading order
4. State in the page: what lives in the URL, page, server
5. How to build pages that everyone can use: labels, contrast, keyboard

Boss level: A slow product page.

### s39: Put your app online

- **Topic:** `operations`. **Needs:** s05. **Default order:** 360.
- **After it you can:** take an app from your laptop to a public address.

1. What hosting is: what a host gives you
2. Managed platform, virtual server, or functions: trade control, work, cost
3. A server from scratch: the order of firewall, app, process manager, reverse proxy, domain, HTTPS
4. The same app, other settings: environments and secrets
5. What to check before you launch: a checklist that catches real problems

Boss level: Launch a club website this weekend.

### s40: Containers

- **Topic:** `operations`. **Needs:** s10. **Default order:** 370.
- **After it you can:** package an app so it runs the same everywhere.

1. What a container solves: what a container packs, against a virtual machine
2. Dockerfile, image, and container: Dockerfile, layers
3. How to make builds small and fast: layer order, multi-stage, small base
4. How to keep data when a container is replaced: volumes, throwaway containers
5. How to run many containers: what an orchestrator does, when you do not need Kubernetes

Boss level: Move an app into containers.

### s41: Release without fear

- **Topic:** `operations`. **Needs:** s14. **Default order:** 380.
- **After it you can:** get changes to users and back out quickly.

1. What a release pipeline does: pipeline stages, fast first
2. How to release without downtime: rolling, blue-green, canary
3. How feature flags work: feature flags, cleaning them up
4. How to change the database during a release: old and new code at once
5. How to decide when to roll back: signals, rollback against fix forward

Boss level: A risky checkout change on Friday.

### s42: Watch it run

- **Topic:** `operations`. **Needs:** s10. **Default order:** 390.
- **After it you can:** know your app is unhealthy before your users tell you.

1. What logs, metrics, and traces show: logs, metrics, traces
2. How to write logs you can search: structured, request id, no secrets
3. Which four numbers to watch first: latency, traffic, errors, saturation
4. What makes a good alert: symptoms not causes, tired teams
5. How to read a trace: reading a trace

Boss level: Add monitoring before a busy evening.

### s43: When it breaks

- **Topic:** `operations`. **Needs:** s16. **Default order:** 400.
- **After it you can:** handle an outage calmly and learn from it.

1. What to do first in an outage: restore service, then find the cause
2. How to share the work in an outage: one lead, updates to users
3. How to find the change that broke it: timeline, deploys, config
4. How to keep part of an app working: degrade, shed load
5. How to write a report after an outage: postmortem, actions with owners

Boss level: A login outage from alert to report.

### s44: Make it faster

- **Topic:** `operations`. **Needs:** s10. **Default order:** 410.
- **After it you can:** measure first, fix the right thing, and prove it.

1. How to measure why an app is slow: baseline, profile
2. Send it fake traffic: load tests, ramp, realistic mix, never on others' sites
3. More CPUs, same speed: waiting on I/O, serial part, Amdahl
4. How to choose what to speed up first: queries, payload, repeated work
5. Did it help: compare the same test, percentiles, one change at a time

Boss level: A slow search page before a big sale.

### s45: Keep the bill small

- **Topic:** `operations`. **Needs:** s15. **Default order:** 420.
- **After it you can:** see what costs money in the cloud and cut it safely.

1. How to read a cloud bill: compute, storage, data leaving, idle
2. Serverless or a server that's always on?: serverless against always on
3. How to prevent a surprise bill: budgets, alerts, limits, runaway loops
4. How to save money on unused parts: right size, turn off, delete old copies
5. Which costs you shouldn't cut: what not to cut, backups and spares

Boss level: Find out why a cloud bill exploded.

### s46: Before you launch: security

- **Topic:** `security`. **Needs:** s10. **Default order:** 430.
- **After it you can:** catch the holes that hit new apps most.

1. Why hiding something doesn't protect it: every check on the server
2. Whose row is it: row level security and ownership tests
3. Which keys must stay secret: client bundles, git history, rotate
4. Why every public address needs a limit: rate, size, cost
5. How to keep packages from others safe: dependencies, updates, install scripts

Boss level: Check an app an AI built in a weekend.

### s47: Logins in depth

- **Topic:** `security`. **Needs:** s10. **Default order:** 440.
- **After it you can:** choose and check a login that holds up.

1. Session or token: where state lives, logout, expiry
2. How "Sign in with" works: OAuth flow in plain steps, what your app gets
3. How a second proof protects a login: one-time codes, authenticator apps, passkeys
4. Forgot my password: reset links, expiry, same answer for unknown emails
5. Who may do what: roles, checks per action

Boss level: Add sign-in to a team app.

### s48: How attacks work

- **Topic:** `security`. **Needs:** s05. **Default order:** 450.
- **After it you can:** recognise common attacks in code and stop them.

1. How SQL injection works: SQL injection and parameters
2. How cross-site scripting works: XSS and escaping
3. How another site can use your login: CSRF and same-site cookies
4. How attackers misuse your server's requests: SSRF, internal addresses
5. How attacks overload a server: denial of service, what a CDN and limits do

Boss level: Check a comment feature for attacks.

### s49: Abuse and bots

- **Topic:** `security`. **Needs:** s46. **Default order:** 460.
- **After it you can:** slow down abuse without hurting real users.

1. Who is a bot: signals, no single proof
2. How to make abuse not worth it: limits, cost to the abuser, fairness
3. Shared accounts and cheaters: server checks, gentle limits
4. Slow, challenge, block: graded response
5. Reports and moderation: queue, automatic and human review, appeals

Boss level: A chat room gets spam.

### s50: From idea to plan with AI

- **Topic:** `agents`. **Needs:** s01. **Default order:** 92.
- **After it you can:** turn a vague idea into a plan an agent can build.

1. Let it ask you: interview before writing
2. Small first version: cut scope, what is out
3. How to write checks for "done": acceptance checks
4. Slice it thin: end-to-end slices, order by risk
5. Hand it over: a plan file a fresh session can follow

Boss level: Plan a chore app for flatmates.

### s51: Design a system with an agent

- **Topic:** `agents`. **Needs:** s50, s15. **Default order:** 94.
- **After it you can:** use an agent to explore designs, and judge what it says.

1. Requirements first: users, numbers, what can go wrong
2. Ask for options, not an answer: two designs with trade-offs
3. Draw it: diagrams as text, check boxes against the code
4. How to find weak spots in a design: ask what fails, what costs
5. How to write down a design decision: short decision records

Boss level: Design a booking system with an agent.

### s52: Debug with an agent

- **Topic:** `agents`. **Needs:** s01. **Default order:** 96.
- **After it you can:** find causes with evidence instead of guesses.

1. Describe the symptom: expected, actual, steps, error
2. How to reproduce a bug: reproduce first
3. How to test a guess about a bug: several causes, one cheap test each
4. How to find a bug by halving the problem: bisect commits, inputs, code
5. Fix the cause and keep it fixed: regression test, look for siblings

Boss level: An order total that is sometimes wrong.

### s53: Work in a big old codebase

- **Topic:** `agents`. **Needs:** s03. **Default order:** 470.
- **After it you can:** make safe changes in code you did not write.

1. Get the map: ask for a tour with file names, verify
2. Find where to change: trace one feature end to end
3. Pin down what it does today: characterization tests
4. Change it in small safe steps: refactor apart from behavior
5. Move many files: scripts, batches, checks after each

Boss level: Update a date library in an old app.

### s54: Agents without accidents

- **Topic:** `agents`. **Needs:** s18. **Default order:** 480.
- **After it you can:** give an agent room to work and no way to ruin things.

1. Practice copy, not production: separate databases and keys
2. What a sandbox does: sandboxes, file and network limits
3. How to make sure you can undo it: backups, dry runs, small steps
4. Ask first or go ahead: which actions need you
5. How to check what an agent really did: logs, spend limits, stop conditions

Boss level: An agent nearly deletes the live database.

### s55: Pick tools and a stack with AI

- **Topic:** `agents`. **Needs:** s01. **Default order:** 490.
- **After it you can:** choose technology for reasons that will still hold next year.

1. Boring is good: known tools, docs, community
2. Why the AI always picks the same: training habit, ask for reasons
3. How to check if a library is still cared for: releases, issues, license, size
4. Try it small: a one-hour spike with a question
5. Can you leave: lock-in, standards, export

Boss level: Choose a stack for a school project.

### s56: Ship with agents in a team

- **Topic:** `agents`. **Needs:** s14, s18. **Default order:** 500.
- **After it you can:** keep quality when agents write most of the code.

1. Why pull requests should be small: pull request size, stacked changes
2. How to describe a pull request: descriptions a reviewer needs
3. An AI review first, a person last: what each catches
4. Keep the house rules: linters, tests, hooks over reminders
5. How to keep understanding your code: owners, explain before merge

Boss level: Review twelve pull requests from agents.

### s57: What a model does

- **Topic:** `aiFeatures`. **Needs:** nothing. **Default order:** 510.
- **After it you can:** predict how a language model behaves so you can build on it.

1. How a model writes text: tokens, context, stop
2. Why the same question gets new answers: sampling, temperature
3. Why a model doesn't remember you: stateless calls, sending history
4. Why models make things up: missing facts, dates, how to ground
5. How to get answers your code can read: structured output, validate, retry

Boss level: Add a "Draft a reply" button.

### s58: Build an agent

- **Topic:** `aiFeatures`. **Needs:** s57. **Default order:** 520.
- **After it you can:** build a loop that uses tools and knows when to stop.

1. How an agent works: think, act, look, repeat
2. How to describe a tool to a model: name, inputs, when to use, errors
3. How to make an agent stop: limits on turns, money, time
4. Flow or agent: fixed steps when you know them
5. How an agent continues after a crash: save progress, safe to repeat steps

Boss level: Build a travel agent with tools.

### s59: Answer from your own data

- **Topic:** `aiFeatures`. **Needs:** s57. **Default order:** 530.
- **After it you can:** build answers grounded in your documents.

1. How AI can answer from your documents: retrieval steps
2. How to split documents for search: chunk size, headings, overlap
3. How to find the right passages: keyword and meaning, rerank
4. How to show where an answer comes from: citations, "I do not know"
5. How to keep private files out of answers: permissions before search, fresh index

Boss level: Build a chatbot for a company handbook.

### s60: Test an AI feature

- **Topic:** `aiFeatures`. **Needs:** s57. **Default order:** 540.
- **After it you can:** know whether a change made answers better or worse.

1. Why normal tests are not enough: varied output, sets of cases
2. How to collect good test cases: from logs and failures, edge cases
3. How to score AI answers: exact checks, rubrics, AI judges and their limits
4. How to compare two prompts or models: same set, enough cases, look at failures
5. How to watch an AI feature after launch: feedback, samples, slow rollout

Boss level: Move a summary feature to a new model.

### s61: Fast and cheap AI

- **Topic:** `aiFeatures`. **Needs:** s57. **Default order:** 550.
- **After it you can:** cut the cost and wait of model calls.

1. What a model call costs: input and output tokens, do the sum
2. How prompt caching saves money: prompt caching, stable text first
3. When a small model is enough: routing, measure quality
4. How to make AI answers feel faster: streaming, shorter output, parallel calls
5. How to save money on work that can wait: batch jobs, limits per user

Boss level: Find out why an AI bill grew ten times.

### s62: Safe AI features

- **Topic:** `aiFeatures`. **Needs:** s58. **Default order:** 560.
- **After it you can:** build AI features that stay safe when the input is hostile.

1. How text can trick a model: prompt injection, untrusted input
2. What makes an AI feature leak data: private data, untrusted text, a way out
3. How to limit what an AI feature can do: least access, act as the user
4. How to check what a model returns: escape, validate, never run blindly
5. When a person should confirm an action: confirm, log, undo

Boss level: An email assistant gets a strange email.

### s63: Start from zero: what code is

- **Topic:** `computerScience`. **Needs:** nothing. **Default order:** 570.
- **After it you can:** read a small program and say what it does.

1. What a program is: order, input, output
2. What a variable is: variables
3. How a program makes choices
4. How a program repeats steps
5. What a function is

Boss level: Read a program that splits a bill.

### s64: Start from zero: your tools

- **Topic:** `computerScience`. **Needs:** nothing. **Default order:** 580.
- **After it you can:** find your way around a project without fear.

1. How files and folders work: paths, project layout
2. How to use a terminal: terminal, commands, where am I
3. How to read an error message: error messages, first line, file and line number
4. What a package is, install, version file
5. How to run a website on your computer: local server, saving, refreshing, stopping

Boss level: Get someone else's project running.
