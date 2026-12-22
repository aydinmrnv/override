# Lesson pool

> **Direction (Aydin, 2026-12-22):** hundreds of approved lesson modules, grouped into categories. Each learner gets their own plan drawn from the pool, can adjust it, and can ask an AI to change it. How plans are built: `04-curriculum.md`, Tailored plans.

The 20 launch units (`s01` to `s20`, 100 lessons) are in `18-lesson-plan.md`. This page lists the 44 units that grow the pool to 64 units and 320 lessons. The topics come from what working engineers teach in public (including the topics of 459 videos by Arjay McCandless), checked against what the launch units already cover. Wording, examples, and exercises are our own, and every claim links to a source.

## Rules for the pool

- A unit is 5 lessons, a checkpoint, and a boss level, and follows the lesson recipe in `04-curriculum.md`.
- A unit stands on its own except for what its **Needs** column names. It never says "as you saw in the last unit".
- Levels per lesson: 1 is the basic idea and its words, 2 is everyday use, 3 is the deep or tricky part. They live in `content/plans.json`.
- A unit joins the app only after its answers pass the pipeline checks and its claims pass the fact check.
- A unit is in the app when it has a file in `content/units/`. The others are written and wait for their fact check (issue #378).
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

1. One machine does it all: why starting on a single server is right, and what shares it
2. Give the database its own machine: two programs fighting for memory and CPU, separate scaling, private network
3. Find the part that is full: read CPU, memory, connections, queue length and pick the bottleneck before adding anything
4. Add the next part, not every part: load balancer, cache, CDN, queue, replica, each matched to one symptom
5. Bigger box or more boxes: vertical and horizontal scaling, limits and cost of each

Boss level: A recipe app gets shared on TV: three stages of growth.

### s22: Do the math first

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 44.
- **After it you can:** turn "a lot of users" into requests per second, servers, and storage.

1. Users into requests: daily users times actions divided by 86,400, rounding to 100,000
2. Plan for the busy hour: average against peak, and why
3. How many servers: measured capacity, headroom, one spare
4. How much storage: writes times size times days times copies
5. The slow few: percentiles p50 p95 p99, why averages hide pain, throughput against latency

Boss level: Size a photo diary app before launch.

### s23: Caching in depth

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 46.
- **After it you can:** choose what to cache, where, for how long, and what happens when it goes stale.

1. Where copies can live: browser, CDN, server memory, shared cache
2. When the copy is old: expiry, deleting on write, versioned names
3. Who writes the copy: cache-aside, write-through, write-behind and what each risks
4. Everyone misses at once: stampede, single flight, spread-out expiry
5. One key gets all the traffic: hot keys, local copies, what never to cache (private data in shared caches)

Boss level: A sports site during the final.

### s24: Events and queues in depth

- **Topic:** `systemDesign`. **Needs:** s16. **Default order:** 210.
- **After it you can:** connect parts with events without losing or repeating work.

1. Tell everyone, know no one: publish and subscribe against calling each service
2. A line or a log: queue against event log, replay, consumer position
3. Keep the order that matters: partition by key, why global order is costly
4. The message nobody can handle: poison messages, dead letter queues, alerts
5. Save and send together: the dual write problem and the outbox pattern

Boss level: An online shop's order events.

### s25: Copies, splits, and agreement

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 220.
- **After it you can:** split and copy data, and know what a reader may see.

1. What a reader may see: strong and eventual consistency, read your own write
2. Split the data: sharding, choosing the key
3. One shard is on fire: hot partitions and fixing the key
4. Ids without a shared counter: random ids, time-ordered ids, ranges
5. When the main copy dies: failover, lost last writes, two leaders

Boss level: A messaging app outgrows one database.

### s26: One app or many services

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 230.
- **After it you can:** decide when to split an app, and split it safely.

1. One app is a fine start: monolith strengths, modules
2. What a split costs: network calls, partial failure, deploys, debugging
3. Cut along the right line: ownership of data, no shared tables
4. One front door: API gateway against load balancer, what belongs there
5. Move out one piece at a time: strangler fig, routing, old and new side by side

Boss level: A shop wants to split out payments.

### s27: Designs: money and limits

- **Topic:** `systemDesign`. **Needs:** s16. **Default order:** 240.
- **After it you can:** design features where a mistake costs money.

1. Rate limiter: token bucket, shared counter, 429 and Retry-After
2. Take a payment: states, idempotency key, webhook confirms, reconcile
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
4. Send the notification: user settings, queue, provider, duplicates
5. Delete a post everywhere: soft delete, copies, caches, delayed cleanup

Boss level: A photo app's home feed.

### s29: Designs: files and video

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 260.
- **After it you can:** design storage, sync, and video delivery.

1. Where files live: object storage and a row of facts in the database
2. Big uploads: chunks, resume, checksum
3. Keep two devices in sync: versions, changed parts, conflicts
4. Play video on a bad connection: several qualities, segments, CDN
5. Work offline first: local save, sync later, conflict rules

Boss level: A cloud drive for students.

### s30: Designs: search and places

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 270.
- **After it you can:** design suggestions, nearby search, and matching.

1. Suggest while typing: prefixes, precomputed top results, debounce
2. What is near me: grid cells, geohash, checking neighbours
3. Find the same thing twice: exact hash against near-duplicate fingerprints
4. Collect pages politely: crawler queue, robots.txt, per-site limits, seen set
5. Is it probably in the set: bloom filters, false positives

Boss level: A food finder app.

### s31: Designs: live and shared

- **Topic:** `systemDesign`. **Needs:** s15. **Default order:** 280.
- **After it you can:** design games, shared documents, and calls.

1. The server is the referee: authoritative server, never trust the client's result
2. Two people type at once: merging edits, operations, last write wins loses text
3. Many small updates: tick rate, sending only changes, nearby players only
4. Calls and streams: peer to peer, relay server, why UDP
5. Pick up where you left off: reconnect, missed events, snapshots

Boss level: A live quiz game.

### s32: Choose a database

- **Topic:** `data`. **Needs:** s08. **Default order:** 290.
- **After it you can:** match a database type to how the data is read and written.

1. Start with relational: why it fits most apps
2. Look it up by key: key-value stores, sessions, what you give up
3. Documents and wide rows: shape, access pattern first
4. Connections as data: graph databases, when joins get deep
5. One database or several: cost of each extra system, analytics copies

Boss level: Pick storage for a fitness app.

### s33: Search that works

- **Topic:** `data`. **Needs:** s08. **Default order:** 300.
- **After it you can:** build search that finds the right thing fast.

1. Why LIKE is not search: scanning, inverted index
2. Words are messy: lowercasing, stemming, typos
3. Best match first: ranking, rare words, boosts
4. Search by meaning: embeddings and vector search, nearest neighbours
5. Keep search in step: index as a copy, rebuild, mixing keyword and meaning

Boss level: Search for a help center.

### s34: Run a database for real

- **Topic:** `data`. **Needs:** s09. **Default order:** 310.
- **After it you can:** keep a live database fast, safe, and recoverable.

1. Share the connections: pooling, limits
2. A backup you never restored: restore tests, how much you may lose, how long it takes
3. Slow all of a sudden: slow query log, active queries, missing index, locks
4. Change a big table while it is used: lock time, small batches, add then fill
5. Two editors, one row: optimistic locking with a version number

Boss level: The database is slow on Monday morning.

### s35: Names, locks, and connections

- **Topic:** `web`. **Needs:** s05. **Default order:** 320.
- **After it you can:** follow a connection from the name to the encrypted page.

1. From name to address: DNS records, TTL, why changes take time
2. The lock in the address bar: HTTPS, certificates, what it does not promise
3. Careful or quick: TCP and UDP
4. Doors on one machine: ports, firewall, localhost
5. The one in the middle: forward and reverse proxy, VPN

Boss level: Point a new domain at your app.

### s36: Live updates

- **Topic:** `web`. **Needs:** s06. **Default order:** 330.
- **After it you can:** choose how news reaches the browser.

1. Ask again and again: polling, long polling, cost
2. One way or both ways: server-sent events against WebSockets
3. Keep a million lines open: connections hold state, publish between servers
4. Someone else calls you: webhooks, signatures, answer fast
5. When the line drops: heartbeats, reconnect with backoff, last event id

Boss level: A live delivery tracker.

### s37: API design in depth

- **Topic:** `web`. **Needs:** s06. **Default order:** 340.
- **After it you can:** design an API that others can use and you can change.

1. REST, GraphQL, or gRPC: fit each to a job
2. Long lists in pages: offset against cursor
3. Change it without breaking it: adding is safe, removing is not, versions
4. Errors people can act on: status, code, message, request id
5. Why is this call slow: one call or fifty, payload size, timing breakdown

Boss level: A public API for a bike rental.

### s38: How pages get built

- **Topic:** `web`. **Needs:** s05. **Default order:** 350.
- **After it you can:** pick where a page is made and make it feel fast.

1. Built on the server or in the browser: SSR, CSR, static
2. What slows the first view: images, scripts, fonts
3. Feel fast: skeletons, optimistic updates, loading order
4. State in the page: what lives in the URL, page, server
5. Everyone can use it: labels, contrast, keyboard

Boss level: A slow product page.

### s39: Put your app online

- **Topic:** `operations`. **Needs:** s05. **Default order:** 360.
- **After it you can:** take an app from your laptop to a public address.

1. Your laptop is not a server: what a host gives you
2. Managed platform, virtual server, or functions: trade control, work, cost
3. A server from scratch: the order of firewall, app, process manager, reverse proxy, domain, HTTPS
4. The same app, other settings: environments and secrets
5. Before you press launch: a checklist that catches real problems

Boss level: Launch a club website this weekend.

### s40: Containers

- **Topic:** `operations`. **Needs:** s10. **Default order:** 370.
- **After it you can:** package an app so it runs the same everywhere.

1. Works on my machine: what a container packs, against a virtual machine
2. Recipe, image, container: Dockerfile, layers
3. Small and quick builds: layer order, multi-stage, small base
4. Data that survives: volumes, throwaway containers
5. Many containers: what an orchestrator does, when you do not need Kubernetes

Boss level: Pack a web app and its database.

### s41: Release without fear

- **Topic:** `operations`. **Needs:** s14. **Default order:** 380.
- **After it you can:** get changes to users and back out quickly.

1. A line of checks: pipeline stages, fast first
2. Swap without downtime: rolling, blue-green, canary
3. Ship it switched off: feature flags, cleaning them up
4. The database moves too: old and new code at once
5. When to go back: signals, rollback against fix forward

Boss level: A risky checkout change on Friday.

### s42: Watch it run

- **Topic:** `operations`. **Needs:** s10. **Default order:** 390.
- **After it you can:** know your app is unhealthy before your users tell you.

1. Three kinds of evidence: logs, metrics, traces
2. Logs you can search: structured, request id, no secrets
3. Four numbers to watch: latency, traffic, errors, saturation
4. Alerts worth waking for: symptoms not causes, tired teams
5. Follow one slow request: reading a trace

Boss level: An app with no monitoring.

### s43: When it breaks

- **Topic:** `operations`. **Needs:** s16. **Default order:** 400.
- **After it you can:** handle an outage calmly and learn from it.

1. Make it work first: restore service, then find the cause
2. Who does what: one lead, updates to users
3. Find what changed: timeline, deploys, config
4. Keep part of it working: degrade, shed load
5. Write it down without blame: postmortem, actions with owners

Boss level: A login outage from alert to report.

### s44: Make it faster

- **Topic:** `operations`. **Needs:** s10. **Default order:** 410.
- **After it you can:** measure first, fix the right thing, and prove it.

1. Measure before you touch it: baseline, profile
2. Send it fake traffic: load tests, ramp, realistic mix, never on others' sites
3. More CPUs, same speed: waiting on I/O, serial part, Amdahl
4. Fix the biggest slice: queries, payload, repeated work
5. Did it help: compare the same test, percentiles, one change at a time

Boss level: A slow search page before a big sale.

### s45: Keep the bill small

- **Topic:** `operations`. **Needs:** s15. **Default order:** 420.
- **After it you can:** see what costs money in the cloud and cut it safely.

1. What you pay for: compute, storage, data leaving, idle
2. Pay per call or per hour: serverless against always on
3. The surprise bill: budgets, alerts, limits, runaway loops
4. Shrink what sits idle: right size, turn off, delete old copies
5. Cheap that costs you: what not to cut, backups and spares

Boss level: A student project gets a large bill.

### s46: Before you launch: security

- **Topic:** `security`. **Needs:** s10. **Default order:** 430.
- **After it you can:** catch the holes that hit new apps most.

1. Hidden is not protected: every check on the server
2. Whose row is it: row level security and ownership tests
3. Keys in the wrong place: client bundles, git history, rotate
4. Limits on everything public: rate, size, cost
5. Other people's code: dependencies, updates, install scripts

Boss level: Check an app an AI built in a weekend.

### s47: Logins in depth

- **Topic:** `security`. **Needs:** s10. **Default order:** 440.
- **After it you can:** choose and check a login that holds up.

1. Session or token: where state lives, logout, expiry
2. Sign in with another account: OAuth flow in plain steps, what your app gets
3. A second lock: one-time codes, authenticator apps, passkeys
4. Forgot my password: reset links, expiry, same answer for unknown emails
5. Who may do what: roles, checks per action

Boss level: Add sign-in to a team app.

### s48: How attacks work

- **Topic:** `security`. **Needs:** s05. **Default order:** 450.
- **After it you can:** recognise common attacks in code and stop them.

1. Data that becomes a command: SQL injection and parameters
2. Data that becomes a page: XSS and escaping
3. A click you did not make: CSRF and same-site cookies
4. Fetch this for me: SSRF, internal addresses
5. Too much traffic: denial of service, what a CDN and limits do

Boss level: Review a comment feature.

### s49: Abuse and bots

- **Topic:** `security`. **Needs:** s46. **Default order:** 460.
- **After it you can:** slow down abuse without hurting real users.

1. Who is a bot: signals, no single proof
2. Free trials forever: limits, cost to the abuser, fairness
3. Shared accounts and cheaters: server checks, gentle limits
4. Slow, challenge, block: graded response
5. Reports and moderation: queue, automatic and human review, appeals

Boss level: A chat room gets spam.

### s50: From idea to plan with AI

- **Topic:** `agents`. **Needs:** s01. **Default order:** 92.
- **After it you can:** turn a vague idea into a plan an agent can build.

1. Let it ask you: interview before writing
2. Small first version: cut scope, what is out
3. Write what done looks like: acceptance checks
4. Slice it thin: end-to-end slices, order by risk
5. Hand it over: a plan file a fresh session can follow

Boss level: Plan a chore app for flatmates.

### s51: Design a system with an agent

- **Topic:** `agents`. **Needs:** s50, s15. **Default order:** 94.
- **After it you can:** use an agent to explore designs, and judge what it says.

1. Requirements first: users, numbers, what can go wrong
2. Ask for options, not an answer: two designs with trade-offs
3. Draw it: diagrams as text, check boxes against the code
4. Attack your own design: ask what fails, what costs
5. Write the decision down: short decision records

Boss level: Design a booking system with an agent.

### s52: Debug with an agent

- **Topic:** `agents`. **Needs:** s01. **Default order:** 96.
- **After it you can:** find causes with evidence instead of guesses.

1. Describe the symptom: expected, actual, steps, error
2. Make it happen on command: reproduce first
3. Guess, then test the guess: several causes, one cheap test each
4. Cut the problem in half: bisect commits, inputs, code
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
2. The box it works in: sandboxes, file and network limits
3. Undo before you do: backups, dry runs, small steps
4. Ask first or go ahead: which actions need you
5. Read what it did: logs, spend limits, stop conditions

Boss level: An agent nearly deletes the live database.

### s55: Pick tools and a stack with AI

- **Topic:** `agents`. **Needs:** s01. **Default order:** 490.
- **After it you can:** choose technology for reasons that will still hold next year.

1. Boring is good: known tools, docs, community
2. Why the AI always picks the same: training habit, ask for reasons
3. Check that it is alive: releases, issues, license, size
4. Try it small: a one-hour spike with a question
5. Can you leave: lock-in, standards, export

Boss level: Choose a stack for a school project.

### s56: Ship with agents in a team

- **Topic:** `agents`. **Needs:** s14, s18. **Default order:** 500.
- **After it you can:** keep quality when agents write most of the code.

1. Small changes get read: pull request size, stacked changes
2. Say what and why: descriptions a reviewer needs
3. An AI review first, a person last: what each catches
4. Keep the house rules: linters, tests, hooks over reminders
5. Keep understanding it: owners, explain before merge

Boss level: Twelve agent pull requests on Monday.

### s57: What a model does

- **Topic:** `aiFeatures`. **Needs:** nothing. **Default order:** 510.
- **After it you can:** predict how a language model behaves so you can build on it.

1. One token at a time: tokens, context, stop
2. Same question, new answer: sampling, temperature
3. It does not remember you: stateless calls, sending history
4. Confident and wrong: missing facts, dates, how to ground
5. Ask for a shape: structured output, validate, retry

Boss level: A support reply button.

### s58: Build an agent

- **Topic:** `aiFeatures`. **Needs:** s57. **Default order:** 520.
- **After it you can:** build a loop that uses tools and knows when to stop.

1. The loop: think, act, look, repeat
2. Describe a tool well: name, inputs, when to use, errors
3. Know when to stop: limits on turns, money, time
4. Flow or agent: fixed steps when you know them
5. Survive a crash: save progress, safe to repeat steps

Boss level: A travel helper agent.

### s59: Answer from your own data

- **Topic:** `aiFeatures`. **Needs:** s57. **Default order:** 530.
- **After it you can:** build answers grounded in your documents.

1. Find, then answer: retrieval steps
2. Cut documents well: chunk size, headings, overlap
3. Get the right pages: keyword and meaning, rerank
4. Show where it came from: citations, "I do not know"
5. Who may read this: permissions before search, fresh index

Boss level: A chatbot for a company handbook.

### s60: Test an AI feature

- **Topic:** `aiFeatures`. **Needs:** s57. **Default order:** 540.
- **After it you can:** know whether a change made answers better or worse.

1. Why normal tests are not enough: varied output, sets of cases
2. Collect real cases: from logs and failures, edge cases
3. Score with code when you can: exact checks, rubrics, AI judges and their limits
4. Compare two versions: same set, enough cases, look at failures
5. Watch it live: feedback, samples, slow rollout

Boss level: A summary feature changes model.

### s61: Fast and cheap AI

- **Topic:** `aiFeatures`. **Needs:** s57. **Default order:** 550.
- **After it you can:** cut the cost and wait of model calls.

1. What a call costs: input and output tokens, do the sum
2. Reuse the start: prompt caching, stable text first
3. Small model first: routing, measure quality
4. Feels faster: streaming, shorter output, parallel calls
5. Not now is cheaper: batch jobs, limits per user

Boss level: A bill that grew ten times.

### s62: Safe AI features

- **Topic:** `aiFeatures`. **Needs:** s58. **Default order:** 560.
- **After it you can:** build AI features that stay safe when the input is hostile.

1. Text is not an order: prompt injection, untrusted input
2. The dangerous mix: private data, untrusted text, a way out
3. Small powers: least access, act as the user
4. Check what comes out: escape, validate, never run blindly
5. A person for the big steps: confirm, log, undo

Boss level: An email assistant gets a strange email.

### s63: Start from zero: what code is

- **Topic:** `computerScience`. **Needs:** nothing. **Default order:** 570.
- **After it you can:** read a small program and say what it does.

1. A program is a list of steps: order, input, output
2. Names for values: variables
3. Choose a path: if and else
4. Do it again: loops
5. Give steps a name: functions

Boss level: Read a tip calculator.

### s64: Start from zero: your tools

- **Topic:** `computerScience`. **Needs:** nothing. **Default order:** 580.
- **After it you can:** find your way around a project without fear.

1. Files and folders: paths, project layout
2. Talk to the computer: terminal, commands, where am I
3. Read the red text: error messages, first line, file and line number
4. Borrowed code: packages, install, version file
5. Run it here: local server, saving, refreshing, stopping

Boss level: Get someone else's project running.
