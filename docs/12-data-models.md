# Data models

Source of truth for shapes. Backend uses zod schemas generated from/consistent with these, iOS mirrors them as `Codable` structs. Field names are camelCase in JSON. Database columns are snake_case.

## Content

> **Units (2026-12-21):** the launch path is `s01` to `s20`, with lessons `s01-l01`, checkpoints `s01-cp`, bosses `s01-boss`, and exercises like `sd_s07_0001`. Examples below that use `u01` ids show the shape, not current content.

> **Pivot (2026-12-17):** the launch path has 12 units (`u01` to `u12`). New payloads for the prompting exercise types, the `verification` record for recorded runs, and the new type prefixes are in "Prompting payloads (pivot)" below. Hand Fix, Build Challenge, and Code X-ray payloads stay documented for Later.

> **Ids (decided 2026-12-03):** units `u01` to `u11`, lessons `u01-l01`, checkpoints `u01-cp`, boss levels `u01-boss`, exercises `<prefix>_u01_0001`. The examples below still use the older `t1-u2` style ids; new content uses the new scheme. Prefix table in `18-lesson-plan.md`.

### Track
```json
{ "id": "t1", "title": "Foundations", "summary": "How code works", "order": 1, "isFree": true, "unitIds": ["t1-u1", "t1-u2"] }
```

### Unit
```json
{
  "id": "t1-u2",
  "order": 20,
  "trackId": "t1",
  "title": "Values and variables",
  "concepts": ["variables", "reassignment", "types"],
  "basedOn": [{ "label": "MDN: Variables", "url": "https://developer.mozilla.org/en-US/docs/Learn_web_development/Core/Scripting/Variables" }],
  "lessonIds": ["t1-u2-l1", "t1-u2-l2"],
  "checkpointLessonId": "t1-u2-cp"
}
```
(Verify every `basedOn` URL resolves before publishing; the pipeline checks links.)

Required `order` (whole number, issue #364): the unit's place in the path, lowest first. Steps of 10 leave room for new units. Ids are names and never change when the path does, because progress is stored by lesson id. The pipeline rejects a missing or repeated `order`.

Optional `freeFrom` (`"YYYY-MM-DD"`, issue #86): early access. Before that local day only paid learners can play the unit; free learners see it locked with "Free on {date}", and tapping opens the paywall (trigger `early_access`). Set it 1 to 2 weeks after the unit ships. Leave it out for units open to everyone.

### Lesson
```json
{
  "id": "t1-u2-l5",
  "unitId": "t1-u2",
  "title": "Catch the AI",
  "step": "checkAI",                 // learnIdea | directAI | checkAI | fixFollowUp | checkpoint | boss (pivot); old values learnByHand and fixByHand still decode
  "estimatedMinutes": 5,
  "exercises": [
    { "kind": "static", "id": "ex_8f2a" },
    { "kind": "pool", "pool": "spotTheBug", "concept": "variables", "difficulty": 1 },
    { "kind": "teachCard", "id": "tc_u01_0003" },
    { "kind": "live", "type": "promptDuel", "goalId": "goal_counter_reset", "fallbackId": "pd_u01_0002_fb" }
  ]
}
```

### Common exercise envelope
Every exercise item:
```json
{
  "id": "stb_t1u2_0017",
  "type": "spotTheBug",
  "unitId": "t1-u2",
  "concepts": ["variables"],
  "difficulty": 1,
  "language": "javascript",
  "basedOn": [{ "label": "MDN: const", "url": "..." }],
  "explanation": "const can't be reassigned. Use let when a value changes.",
  "altExplanation": "A const is locked after you set it. Since the score goes up, it needs let.",
  "verification": { "passed": true, "checks": ["tests-fail-buggy", "tests-pass-fixed", "lint"], "verifiedAt": "2026-12-01T10:00:00Z", "pipelineVersion": "1.0.0" },
  "payload": { }
}
```

### Payloads by type

**predictOutput**
```json
{ "code": ["let a = \"2\";", "let b = 2;", "console.log(a + b);"], "options": ["4", "22", "\"2\"2", "Error"], "answerIndex": 1 }
```

**tapTheLine**
```json
{ "prompt": "Tap the line that makes the counter start at 1.", "code": ["..."], "answerLines": [0] }
```

**fillBlank**
```json
{ "code": ["let total = 0;", "for (let i = 0; i {{0}} items.length; i++) {"], "blanks": [{ "accepted": ["<"] }], "wordBank": ["<", "<=", ">", "=="] }
```
For prompts, `text` replaces `code` (exactly one of the two is set). `prompt` (the question above it) is optional; the app shows "Fill in the blanks." when it is missing.
```json
{ "prompt": "Fill in the blanks so the AI knows the format and the length.", "text": "Summarize this report for my team {{0}}, {{1}}.", "blanks": [{ "accepted": ["in 3 bullets"] }, { "accepted": ["under 60 words"] }], "wordBank": ["make it good", "in 3 bullets", "under 60 words", "as you see fit"] }
```
Placeholders are `{{0}}` to `{{n-1}}`, each once, one per blank. Every accepted token is in `wordBank`, the bank has at least one distractor, and each chip can be placed once.

**orderSteps**
```json
{ "prompt": "Put these in order.", "items": ["...", "..."], "correctOrder": [2, 0, 1, 3], "acceptedOrders": [[2, 1, 0, 3]] }
```
`items` are shown in the stored order, so that order must not already be a right answer. `correctOrder` lists item indices in the right sequence; `acceptedOrders` (optional) lists other right sequences. Code steps (AI for Coding) set the envelope `language` and render in SF Mono.

**systemDesign** (hands-on, 2026-12-21)
```json
{
  "mode": "build",                  // build | trace | find
  "prompt": "The product page is slow at noon. Finish the design so it stays fast.",
  "facts": ["1,000 reads for every change"],
  "nodes": [
    { "id": "app", "kind": "server", "label": "App server", "detail": "95% CPU" },
    { "id": "s1", "label": "Check first", "accepted": ["cache"], "ifWrong": "Every read still hits the database.",
      "ifWrongBy": [{ "component": "queue", "note": "A queue is for work that can wait." }] },
    { "id": "db", "kind": "database", "label": "Database" }
  ],
  "rows": [["app"], ["s1"], ["db"]],
  "links": [{ "from": "app", "to": "s1" }, { "from": "s1", "to": "db", "dashed": true }],
  "components": [{ "id": "cache", "kind": "cache", "label": "Cache" }, { "id": "queue", "kind": "queue", "label": "Queue" }],
  "path": [{ "node": "app", "note": "Needs product 42" }, { "node": "s1", "note": "Has it in memory" }]
}
```
A node with `accepted` is an empty slot (build only). `rows` place every node once, top to bottom, at most 3 per row. `path` is the simulated run in build mode and the answer in trace mode; each hop needs a link. Find mode has `answerNodeIds` instead. Kinds are listed in `pipeline/src/schemas.ts` (`NodeKindSchema`); the app draws an unknown kind as a plain box.

**packContext** (hands-on, 2026-12-21)
```json
{
  "prompt": "The login test fails. Pack what the AI needs to fix it.",
  "unit": "tokens",                 // tokens | lines
  "budget": 8000,
  "startsFull": false,              // true: a memory file to trim
  "items": [{ "id": "test", "title": "login.test.ts", "detail": "The failing test", "cost": 1200, "keep": "must", "why": "Says what should happen." }]
}
```
`keep` is `must`, `ok`, or `cut`. The `must` items fit the budget and all items together do not.

**driveAgent** (hands-on, 2026-12-21)
```json
{
  "task": "You asked an agent to fix a coupon bug in the cart.",
  "steps": [{
    "agent": [{ "kind": "edits", "text": "cart.ts  +4 -2" }, { "kind": "says", "text": "Fixed!" }],
    "question": "What do you do?",
    "choices": [{ "text": "Merge it.", "reply": "Nobody ran it." }, { "text": "Run the cart tests.", "reply": "2 failed." }],
    "answerIndex": 1
  }]
}
```
Event kinds: `says`, `runs`, `edits`, `output`. Every choice has a `reply`, shown when it is picked.

**runQuery** (hands-on, 2026-12-21)
```json
{
  "prompt": "Show the names of customers in Oslo.",
  "tables": [{ "name": "customers", "columns": ["id", "name", "city"], "rows": [["1", "Ana", "Oslo"], ["2", "Ben", "Rome"]] }],
  "query": ["SELECT name", "FROM customers", "WHERE {{0}};"],
  "slots": [{ "options": ["city = 'Oslo'", "city = 'Rome'"] }],
  "answer": [0],
  "results": [{ "picks": [0], "columns": ["name"], "rows": [["Ana"]] }, { "picks": [1], "columns": ["name"], "rows": [["Ben"]] }]
}
```
`results` has one entry per combination, with `columns` and `rows`, or `error`. At most one slot per query line. A `NULL` cell is a null.

**multipleChoice**
```json
{ "prompt": "...", "options": ["...", "..."], "answerIndex": 0 }
```

**pickBetterPrompt**
```json
{ "goal": "A button that counts clicks and resets at 10", "options": ["make a counter", "Make a button labeled Count. Each tap adds 1 to a number shown above it. When it reaches 10, reset to 0."], "answerIndex": 1, "whyBetter": "It says what to show, what happens on tap, and the exact reset rule." }
```

**spotTheBug**
```json
{
  "task": "Add up the price of every item in the cart.",
  "code": ["function cartTotal(items) {", "  let total = 0;", "  for (let i = 1; i < items.length; i++) {", "    total += items[i].price;", "  }", "  return total;", "}"],
  "hasBug": true,
  "bugLines": [2],
  "bugType": "off-by-one",
  "diagnosisOptions": ["Skips the first item", "Adds prices as text", "Never returns", "Loops forever"],
  "diagnosisAnswerIndex": 0,
  "fixOptions": ["  for (let i = 0; i < items.length; i++) {", "  for (let i = 1; i <= items.length; i++) {", "  for (let i = 0; i <= items.length; i++) {"],
  "fixAnswerIndex": 0,
  "fixedCode": ["..."],
  "ai": { "claim": "Trust me, this totals the cart.", "caughtLine": "Ok fine. I skipped the first item." }
}
```

**codeReview**
```json
{
  "prTitle": "Add API call for weather",
  "prDescription": "Fetches the weather and shows it. Works great!",
  "code": ["..."],
  "verdict": "security",            // approve | bug | security | overcomplicated
  "problemLines": [1],
  "explanation": "The API key is in frontend code, so anyone can copy it. Keep keys on a server."
}
```

**handFix**
```json
{ "code": ["..."], "editableLine": 2, "showBugHighlight": true, "acceptedFixes": ["for (let i = 0; i < items.length; i++) {"], "tests": "/* JS test source run in JavaScriptCore */" }
```

**buildChallenge (definition)**
```json
{
  "id": "bc_signup_email",
  "title": "Signup form",
  "brief": "Build a signup form that rejects invalid emails and shows an error message.",
  "requirements": [
    { "id": "r1", "label": "Has an email input with a label" },
    { "id": "r2", "label": "Shows an error for an invalid email" },
    { "id": "r3", "label": "No error for a valid email" }
  ],
  "testScript": "/* injected JS, reports results via webkit.messageHandlers.results.postMessage */",
  "axeRules": ["label", "button-name", "color-contrast"],
  "sparkCost": 3,
  "maxAttempts": 5
}
```

**teachCard**
```json
{ "title": "Strings and numbers", "body": "Text in quotes is a string, even when it looks like a number. Adding a string and a number joins them.", "code": ["\"2\" + 2  // \"22\""], "glossaryTerm": "string",
  "steps": [
    { "title": "The server saves the order", "text": "...", "code": ["..."], "highlight": [0] },
    { "text": "...", "table": { "name": "orders", "columns": ["id", "total"], "rows": [["1", "40"]] }, "highlight": [0] },
    { "text": "...", "flow": { "items": ["Browser", "Server", "Database"], "active": 1 } },
    { "text": "...", "note": { "label": "Prompt", "text": "..." } },
    { "text": "...", "diagram": { "nodes": [{ "id": "web", "kind": "server", "label": "Server" }, { "id": "db", "kind": "database", "label": "Database", "detail": "98% CPU" }], "rows": [["web"], ["db"]], "links": [{ "from": "web", "to": "db" }], "active": ["db"] } },
    { "text": "...", "sequence": { "actors": ["Browser", "Server"], "messages": [{ "from": 0, "to": 1, "text": "GET /notes/5" }, { "from": 1, "to": 0, "text": "200 OK", "dashed": true }], "active": 1 } },
    { "text": "...", "chart": { "kind": "bar", "title": "Rows read", "labels": ["No index", "Index"], "series": [{ "values": [2000000, 1] }], "basis": "example" }, "highlight": [1] },
    { "text": "...", "scene": { "parts": [{ "id": "browser", "kind": "client", "label": "Browser", "address": "shop.com", "text": "Loading" }, { "id": "web", "kind": "server", "label": "Web server", "items": [{ "label": "Blue mug", "value": "$12" }], "marked": 0 }], "rows": [["browser"], ["web"]], "messages": [{ "from": "browser", "to": "web", "text": "GET /mugs", "code": true }], "active": ["web"] } }
  ] }
```
`steps` is optional (1 to 5). Each step has `text`, a `title` that sums it up (max 40 characters, on every step of a card or on none; without one the card's `title` stays), and at most one of `code` (max 8 lines), `table` (max 5 columns, 8 rows), `flow` (2 to 6 items, `loop: true` when the last leads back to the first), `note`, `diagram`, `sequence`, `chart`, `scene`, or `map`. `highlight` marks zero-based code lines, table rows, or a chart's bars, parts, or lines.
- `diagram`: 2 to 9 `nodes` (same `kind` list as `systemDesign`), placed once each in `rows` (max 3 per row, 6 rows). `active` lists marked node ids.
- `sequence`: 2 or 3 `actors`, 1 to 6 `messages` between actor indices. A `dashed` message is an answer. A `lost` one never arrives: its arrow stops halfway at a cross, and its text says so too. `active` is a message index.
- `chart`: `kind` is `bar`, `line`, or `parts`. 2 to 6 `labels` (`line`: up to 8) and one `series` of values from 0 up (`line`: up to two, each with a `name`). `unit` is shown with every value. `line` needs `xLabel`. `basis` is `source` (needs `source: { label, url }`), `calculated` (needs `note`), or `example`.
- `scene`: 2 to 4 `parts`, placed once each in `rows` (1 or 2 per row). A part has a `kind` (same list) and a `label`, and may have `text`, up to 4 `items` (`label`, optional `value`) with one `marked`, and a `detail` in code type (an IP address, a stored cookie). An `address` makes it a browser window, which may have a `button`; its `label` is then only spoken. Up to 4 `messages` go between neighbors, in the order they happen: side by side they are only an arrow (no `text`), between rows they need `text` (`code: true` when it is sent word for word). A `held` message is not sent yet. `active` lists the parts the text talks about; parts that are neither active nor sending or receiving step back.
- `map`: 1 to 10 `places` (`name`, `latitude` from -57 to 78, `longitude`). `trip: { from, to }` draws the shortest way between two of them (indices of `places`) with its length, which the app works out. `active` is the index of the place the text talks about. Only that place and the ends of the trip have their name on the map.

**bossLevel** (lesson with `step: "boss"`)
```json
{ "unitId": "u01", "title": "Ship a tip calculator", "freePreviewSteps": 1, "steps": [ { "kind": "live", "type": "buildChallenge", "challengeId": "bc_u01_boss_1", "fallbackId": "bc_u01_boss_1_fb" } ] }
```

**Fallbacks.** Every `live` exercise reference carries a `fallbackId` pointing to a static, verified item (usually `multipleChoice` or `pickTheBetterPrompt` shaped). The app uses it offline, when out of Sparks, or on `DAILY_CAP_REACHED`.

**teachItBack**
```json
{ "question": "Why does this loop never stop?", "code": ["..."], "referenceExplanation": "...", "keyIdeas": ["i never changes", "condition stays true"], "misconceptions": ["the loop is too long"] }
```

## Prompting payloads (pivot)

Added 2026-12-17 for the pivot (issue #108). Grading tiers and verification methods are defined in `05-exercise-types.md`. In the common envelope, `language` is optional and omitted for text-only items.

### Type prefixes (pivot)

| Prefix | Type (`type` field) | Tier | Live AI | Sparks |
|---|---|---|---|---|
| `tc` | Teach card (`teachCard`) | Not graded | No | 0 |
| `mc` | Multiple Choice (`multipleChoice`) | A | No | 0 |
| `ord` | Order the Steps (`orderSteps`) | A | No | 0 |
| `fb` | Fill the Blank (`fillBlank`); for prompts, `code` is replaced by `text` | A | No | 0 |
| `sd` | System Design (`systemDesign`) | A | No | 0 |
| `ctx` | Pack the Context (`packContext`) | A | No | 0 |
| `drv` | Drive the Agent (`driveAgent`) | A | No | 0 |
| `rq` | Run the Query (`runQuery`) | A | No | 0 |
| `ttp` | Tap the Part (`tapThePart`) | A | No | 0 |
| `pbp` | Pick the Better Prompt (`pickBetterPrompt`), with optional follow-up mode | A | No | 0 |
| `btp` | Build the Prompt (`buildThePrompt`) | A | No | 0 |
| `pws` | Predict What the AI Will Say (`predictAISays`) | A | No | 0 |
| `sth` | Spot the Hallucination (`spotHallucination`), Find / Diagnose / Fix | A | No | Pool rules |
| `sth+ex` | Spot the Hallucination with the live Explain step (`explain: true` on the lesson ref) | C | Yes | 1 |
| `pd` | Prompt Duel (`promptDuel`) | B (+ C advisory score) | Yes | 1 |
| `tib` | Teach It Back (`teachItBack`) | C | Yes | 1 |
| `stb`, `cr`, `po` | Spot the Bug, Code Review, Predict the Output (Unit 12 only) | A | No | As before |

### Text spans

Prompts, AI answers, and sources are arrays of spans so they can be tapped and highlighted.
```json
{ "id": "s3", "text": "The study found a 40% drop in costs.", "role": "ai" }
```
`role` is `user`, `ai`, or `source`. Span ids are unique within one exercise. A span renders inline after the previous span unless `"break": true` starts a new paragraph.

### Verification record (recorded runs)

Items checked by recorded runs extend `verification` with:
```json
{
  "passed": true,
  "method": "recordedRuns",                 // recordedRuns | sourceInExercise | citedFact | codeExecution
  "checks": ["threshold-met"],
  "verifiedAt": "2026-12-20T10:00:00Z",
  "pipelineVersion": "2.0.0",
  "runs": [
    { "model": "claude-haiku-5-5", "option": 0, "runs": 5, "passed": 5 },
    { "model": "gemini-flash", "option": 0, "runs": 5, "passed": 4 },
    { "model": "claude-haiku-5-5", "option": 1, "runs": 5, "passed": 1 },
    { "model": "gemini-flash", "option": 1, "runs": 5, "passed": 0 }
  ],
  "recordsPath": "records/pbp_u03_0004.json"
}
```
Full outputs live in the pipeline's run records (not shipped in packs). Packs ship only the outputs an item shows to learners (`recordedOutputs` below). The model names are examples; the pinned list lives in pipeline config.

### Fixed checks

Used by Prompt Duel requirements and by recorded runs. Each check is deterministic.
```json
{ "id": "r1", "label": "3 bullet points", "kind": "bulletCount", "equals": 3 }
```
`kind` values: `bulletCount` (`equals`, `min`, `max`), `wordCount` (`min`, `max`), `includesAll` (`values`: strings, case-insensitive), `includesAny`, `excludesAll`, `matchesPattern` (`pattern`: a regular expression), `validJSON` (optional `requiredKeys`), `lineCount` (`min`, `max`), `endsWithQuestion`.

### tapThePart
```json
{
  "prompt": "Tap the part that makes this prompt vague.",
  "spans": [
    { "id": "s1", "text": "Write something about our new product", "role": "user" },
    { "id": "s2", "text": " for the newsletter.", "role": "user" }
  ],
  "answerSpanIds": ["s1"],
  "allowsMultiple": false
}
```

### pickBetterPrompt (extended)
The existing shape stays. Optional fields:
```json
{
  "mode": "followUp",                       // single (default) | followUp
  "conversation": [
    { "role": "user", "text": "Summarize this report for my team." },
    { "role": "ai", "text": "(a 400-word summary)" }
  ],
  "goal": "Get a summary the team will actually read.",
  "options": ["Try again", "Shorter: 3 bullets, and keep the deadline", "Start a new chat and paste the report again"],
  "answerIndex": 1,
  "whyBetter": "It says exactly what to change and keeps what was already right.",
  "checks": [ { "id": "c1", "label": "3 bullets", "kind": "bulletCount", "equals": 3 } ],
  "recordedOutputs": [ { "option": 0, "text": "..." }, { "option": 1, "text": "..." } ]
}
```

### buildThePrompt
```json
{
  "goal": "Get a polite reply to a client who is two weeks late paying.",
  "slots": [
    { "id": "goal", "label": "Goal", "required": true, "accepted": ["c1"] },
    { "id": "audience", "label": "Audience", "required": true, "accepted": ["c2"] },
    { "id": "constraints", "label": "Constraints", "required": false, "accepted": ["c3", "c4"] },
    { "id": "format", "label": "Format", "required": true, "accepted": ["c5"] }
  ],
  "chips": [
    { "id": "c1", "text": "Write a reminder that the invoice is 2 weeks late" },
    { "id": "c2", "text": "for a long-time client I want to keep" },
    { "id": "c3", "text": "friendly but firm" },
    { "id": "c4", "text": "under 120 words" },
    { "id": "c5", "text": "as an email with a subject line" },
    { "id": "c6", "text": "make it good", "never": false },
    { "id": "c7", "text": "here are the client's bank details: ...", "never": true }
  ],
  "checks": [ { "id": "k1", "label": "Under 120 words", "kind": "wordCount", "max": 120 } ],
  "recordedOutputs": [ { "chipIds": ["c1", "c2", "c3", "c5"], "text": "..." } ]
}
```
Grading: every `required` slot holds one of its `accepted` chips, no chip with `never: true` is used, and every placed chip is accepted for its slot. Chips not placed are ignored.

### predictAISays
```json
{
  "spans": [ { "id": "p1", "text": "Give me 3 sources on how sleep affects memory, with links.", "role": "user" } ],
  "question": "What will the AI most likely do?",
  "options": [
    "Give 3 sources, and some may not exist or have wrong links",
    "Refuse because it can't browse",
    "Ask which kind of memory you mean",
    "Give 3 sources that all check out"
  ],
  "answerIndex": 0,
  "recordedOutput": { "model": "claude-haiku-5-5", "text": "..." },
  "explanation": "Without a search tool, the AI predicts what sources usually look like. Links are often made up."
}
```
Requires `verification.method: "recordedRuns"`. Each item may also store `requiresTools: false` to make clear the runs were done without web search.

### spotHallucination
```json
{
  "task": "Summarize the article in 3 points.",
  "source": [
    { "id": "src1", "text": "The city added 12 bike lanes in 2025.", "role": "source" },
    { "id": "src2", "text": "Ridership rose 18% over the year.", "role": "source" }
  ],
  "answer": [
    { "id": "a1", "text": "The city added 12 bike lanes.", "role": "ai", "supportedBy": ["src1"] },
    { "id": "a2", "text": "Ridership rose 18%.", "role": "ai", "supportedBy": ["src2"] },
    { "id": "a3", "text": "Accidents fell by half.", "role": "ai", "supportedBy": [] }
  ],
  "hasHallucination": true,
  "hallucinationSpanIds": ["a3"],
  "hallucinationType": "invented-fact",
  "diagnosisOptions": ["Not in the article", "Wrong number", "Outdated", "Quote changed meaning"],
  "diagnosisAnswerIndex": 0,
  "fixOptions": ["Are you sure?", "For each point, quote the sentence from the article that supports it", "Write it again"],
  "fixAnswerIndex": 1,
  "ai": { "claim": "Trust me, it's all in there.", "caughtLine": "You're right, the article never mentions accidents." }
}
```
`hallucinationType` values are the taxonomy in `05-exercise-types.md`. Verification (`sourceInExercise`): every answer span with an empty `supportedBy` is in `hallucinationSpanIds` and vice versa, every `supportedBy` id exists in `source`, and `hasHallucination` matches. For a no-hallucination item, `hallucinationSpanIds` is empty and the learner taps "All supported".

### promptDuel (goal definition)
```json
{
  "goal": "Turn this email into 3 bullet points for your boss. Under 50 words. Keep the deadline.",
  "source": [ { "id": "e1", "text": "(the email)", "role": "source" } ],
  "maxPromptChars": 400,
  "chips": null,
  "requirements": [
    { "id": "r1", "label": "3 bullet points", "kind": "bulletCount", "equals": 3 },
    { "id": "r2", "label": "Under 50 words", "kind": "wordCount", "max": 50 },
    { "id": "r3", "label": "Keeps the deadline", "kind": "includesAny", "values": ["Friday", "Dec 19"] }
  ],
  "rubric": { "keyIdeas": ["states the audience", "states the length", "asks for bullets"], "version": "pd-rubric.v1" },
  "referencePrompt": "Summarize this email for my boss in exactly 3 bullet points, under 50 words total. Keep the deadline.",
  "weakPrompts": ["summarize this"],
  "fallbackId": "btp_u03_0007"
}
```

**PromptDuelResponse (pivot)** replaces the code-shaped response:
```json
{ "answer": "...", "requirementResults": [ { "id": "r1", "passed": true } ], "promptScore": 3, "missingIdeas": ["states the audience"], "betterPrompt": "...", "promptVersion": "prompt-duel.v2" }
```
Requirement checks run on the backend and are re-run on device from the same definitions, so the app shows the same results offline from a cached answer. As built (issue #72): each requirement result also carries its `label`, `promptScore` and `betterPrompt` are `null` (and `missingIdeas` empty) when the advisory scoring call fails, and the response adds `sparksRemaining`.

### teachItBack (pivot)
Unchanged shape; `code` becomes optional and `context` (spans) can be used instead.

### Internal names
Database tables and Spark reasons keep their names (`daily_bugs`, `daily_bug_results`, `spend_explain_bug`) to avoid migration churn. Only user-facing copy says Daily Catch. Spot the Hallucination Explain spends use `spend_explain_bug`.

## Live AI responses

**PromptDuelResponse**
```json
{ "code": ["..."], "assumptions": ["Reset goes back to 0"], "matchesIntentQuestion": "Did you want it to reset to 0 or 1?", "promptScore": 3, "betterPrompt": "...", "promptVersion": "prompt-duel.v1" }
```

**BuildResponse**
```json
{ "html": "<!doctype html>...", "promptVersion": "build.v1", "attempt": 2, "sparksRemaining": 41 }
```

**TeachItBackResponse**
```json
{ "result": "partial", "missingIdea": "i never changes", "correction": "The loop needs i to grow each time, or the condition stays true forever." }
```
As built (issue #73), the response also has `referenceExplanation` (the stored reference, `null` on pass), `promptVersion`, and `sparksRemaining`. `result` is computed in code from the grader's per-item marks; `missingIdea` is the first stored key idea the answer missed (`null` on pass); `correction` is the grader's one sentence of advice and never changes `result`. Prompting items can put a prompt or AI answer in an optional `context` string instead of `code`.

## Learning plan

Built in the app (`LearningPlan` in LearnKit), stored in `profiles.learning_plan`. Zod schema: `_shared/schemas/plan.ts`. Rules: `04-curriculum.md`, Tailored plans.

```json
{
  "answers": { "experience": "usedByOthers", "aiUse": "agent", "goal": "buildApp", "knownTopics": ["web", "git"] },
  "units": [
    { "unitId": "s05", "optionalLessonIds": ["s05-l01", "s05-l02"] },
    { "unitId": "s06", "optionalLessonIds": [] }
  ]
}
```

- `experience`: `nothingYet`, `somethingSmall`, `usedByOthers`, `softwareJob`. `aiUse`: `notYet`, `chat`, `agent`. `goal`: `buildApp`, `codeWithAgents`, `designSystems`, `learnFoundations`.
- `units` is the plan in order. Lessons not listed as optional are required. Units not listed come after the plan.
- A stored plan in another shape reads as `null`, and the app makes a new one.

## User data (Postgres)

| Table | Key columns |
|---|---|
| `profiles` | `id (uuid, = auth.users.id)`, `display_name`, `experience_level`, `goal`, `daily_goal_minutes`, `timezone`, `reminder_time`, `reminder_auto (bool)`, `created_at`, `learning_plan (jsonb, nullable)` |
| `lesson_progress` | `user_id`, `lesson_id`, `completed_at`, `xp`, `accuracy`, `is_replay` |
| `unit_progress` | `user_id`, `unit_id`, `checkpoint_passed_at`, `tested_out (bool)`, `boss_steps_passed` |
| `exercise_attempts` | `user_id`, `exercise_id`, `type`, `correct`, `time_ms`, `created_at` |
| `seen_items` | `user_id`, `item_id`, `seen_at` |
| `streaks` | `user_id`, `current`, `longest`, `last_active_date`, `freezes`, `freezes_granted_month` |
| `xp_events` | `user_id`, `amount`, `reason`, `created_at` |
| `spark_ledger` | `id`, `user_id`, `delta (int)`, `reason`, `ref_id`, `created_at` (append-only) |
| `purchases` | `user_id`, `product_id`, `transaction_id` (unique), `original_transaction_id`, `type`, `expires_at`, `status`, `environment`, `revenuecat_event_id` (latest event), `revenuecat_app_user_id`, `sparks` (pack size for consumables) |
| `revenuecat_events` | `id` (RevenueCat event id, pk), `type`, `app_user_id`, `user_id`, `product_id`, `transaction_id`, `environment`, `outcome`, `received_at` (service role only) |
| `entitlements` (view) | computed: `is_paid`, `plan`, `expires_at` |
| `ai_calls` | `id`, `user_id`, `tier (free/paid)`, `use_case`, `provider`, `model`, `input_tokens`, `output_tokens`, `cost_usd`, `latency_ms`, `success`, `prompt_version`, `created_at` |
| `daily_bugs` | `date (pk)`, `item_id` |
| `daily_bug_results` | `user_id`, `date`, `solved`, `time_ms` |
| `referrals` | `inviter_id`, `invitee_id`, `status`, `created_at` |
| `content_packs` | `unit_id`, `version`, `path`, `checksum`, `item_count`, `published_at` |
| `content_retired_items` | `item_id`, `retired_at` (items pulled after shipping; returned by `GET /content/manifest`) |
| `leagues` (V1.1) | `week`, `tier`, `user_id`, `xp` |

## Spark reasons (enum)
`daily_grant`, `monthly_grant`, `purchase`, `referral_inviter`, `referral_invitee`, `streak_bonus`, `unit_complete`, `spend_pool`, `spend_prompt_duel`, `spend_teach_back`, `spend_explain_bug`, `spend_build`, `refund`, `admin_adjust`.
