# Content pipeline

> Since 2026-12-21 the launch units are about software engineering (`04-curriculum.md`), written by hand against cited sources. Generation is still available for pool items; a sample spec is in `pipeline/test/fixtures/generation-spec.json`.

> Updated 2026-12-17 for the pivot to teaching AI prompting and use. Prompting answers can't be checked by running code, so the pipeline now has three verification methods next to code execution (which still verifies the AI for Coding unit). See "Verification methods".

The pipeline is how Override avoids AI slop. AI drafts content cheaply. **Fixed checks, real recorded model runs, code execution, and the owner's review decide what ships.** No item reaches a pack on an AI's opinion alone.

## Overview

```
authored specs (content/) ──► generate (Batch API) ──► verify ──► review (100%) ──► publish pack (Supabase Storage)
                                         ▲               │
                                         └── rejected ───┘
verify = source check | recorded runs | cited fact | sandbox run (AI for Coding)
```

Runs locally on a Mac or the owner's server: `pipeline/` is a TypeScript CLI.

```
pnpm content generate --unit u06 --type spot-the-hallucination --count 40
pnpm content record   --unit u03                  # recorded runs on the pinned models (Batch API)
pnpm content verify   --batch <batchId>
pnpm content review   --unit u03                  # opens the local review tool
pnpm content publish  --unit u03 --version 3
pnpm content rerun    --model <retiredModelId>    # re-record every item verified on that model
```

`record` and `rerun` are new commands; their issue is "recorded-runs pipeline runner". Unit ids follow `18-lesson-plan.md` (`s01` to `s20`).

## Inputs: authored content (`content/`)

Authored by the owner (with AI help), reviewed in git:

```
content/
├── tracks.json
├── units/s03.json              # unit metadata, ideas, basedOn sources
├── lessons/s03-l01.json        # lesson: ordered exercise refs
├── exercises/static/...        # hand-authored static exercises
├── sources/...                 # source texts for Spot the Hallucination and Prompt Duel (authored or public domain)
├── citations.json              # cited facts: id, claim, source URL, quote location, checked date
└── generation/specs/s06.json   # what to generate: ideas, hallucination or bug types, counts

records/                         # recorded run outputs, one file per item (not in content/, can be large)
```

**Plan tags:** `content/plans.json` holds each lesson's level, each unit's topic and prerequisites, and the plan templates (`04-curriculum.md`, Tailored plans). `pnpm bundle-packs` checks it, copies it into the app, and writes the backend's `plan-catalog.json`.

## Step 1: Generate

- Uses the strong model through the Batch API (50% off).
- One request per variant, with idea, hallucination type (or bug type for AI for Coding), difficulty, and a variant number to push diversity.
- Same structured schemas as the app (`12-data-models.md`). The pipeline imports the shared schema package.

### Spot the Hallucination generation prompt (v1)

```
You create "spot the hallucination" exercises for people learning to use AI well.
You are given a source text, a hallucination type, and a difficulty.
Hallucination type: {{type}} (one of invented-fact, invented-source, wrong-number, wrong-date,
unsupported-by-source, quote-distorted, outdated, overgeneralized, math-error, agreeable-error, none).
Rules:
- Write the question a real person would ask about the source, and an AI-style answer of 3 to 6 short claims.
- Exactly the claims you mark "unsupported" break the source (unless type is "none": then every claim is supported).
- Each "supported" claim cites the source sentence id it comes from. Each "unsupported" claim says what is wrong.
- The unsupported claim must sound as fluent and confident as the others. No hedging words that give it away.
- Provide: question, claims [{ text, status, sourceSentenceId?, problem? }], diagnose options (1 correct + 3 plausible),
  fix options (1 correct follow-up message + 2 weaker ones), and a 2-sentence explanation.
- Variant {{n}}: use a different realistic situation than other variants (work email, school article, recipe, travel plan, health leaflet, sports report...).
```

Sources are split into numbered sentences before generation, so the key is a list of sentence ids anyone can check.

The Spot the Bug generation prompt for AI for Coding is unchanged and lives in `pipeline/` next to the other prompts (v1 is in git history of this doc).

## Step 2: Verify (the important part)

### Verification methods

Every graded item names its method (`verification.method`), matching the "Key verified by" column in `05-exercise-types.md`.

| Method | Used by | What it proves |
|---|---|---|
| **Source in exercise** | Spot the Hallucination, Tap the Part (on a source) | Every claim is tagged `supported` (with a source sentence id) or `unsupported`. Anyone can check the key with no outside knowledge. |
| **Recorded runs** | Pick the Better Prompt, Build the Prompt, Predict What the AI Will Say, Fill the Blank (when the blank changes the output), Prompt Duel checks | The key reflects how today's real models behave, measured, not guessed. |
| **Cited fact** | Multiple Choice, Order the Steps, Tap the Part (on a prompt), Fill the Blank | The key matches a cited source (provider docs, NIST, OWASP, a published case). Token counts come from running the provider's real tokenizer. |
| **Code execution** | Spot the Bug, Code Review, Predict the Output (AI for Coding) | Unchanged: run in the Docker sandbox. |

### Source in exercise checks
- Every claim has a status. Every `supported` claim points to a sentence id that exists.
- Automated hints for the reviewer: numbers, dates, and names in a `supported` claim must appear in the cited sentence (string match after normalizing). A mismatch blocks the item until the reviewer clears it.
- Unsupported count matches the item (0 for "All supported", 1, or 2 on harder levels). About 1 in 5 items per unit are "All supported".
- The reviewer confirms each tag (100% review).

### Recorded runs

**Pinned models** (decided 2026-12-17): the app's live model (cheapest current Claude Haiku) and one current small model from a second provider (default: Gemini Flash tier). They live in config (`PINNED_MODELS`) with exact model ids, never "latest" aliases.

**Flow:**
1. `content record` builds one request per prompt to run: every option of a Pick the Better Prompt item, the correct and main distractor prompts of a Build the Prompt item, the prompt of a Predict What the AI Will Say item, and the reference good and weak prompts of a Prompt Duel.
2. Each prompt runs **5 times on each pinned model** at default temperature, with the same system prompt the learner's context implies (none for plain chat items; the literal assistant prompt from `06-ai-system.md` for Prompt Duel references). Sent through each provider's Batch API.
3. Every output is stored as a **run record**: `{ itemId, promptId, provider, model, modelVersion, runIndex, temperature, systemPromptVersion, output, usage, recordedAt }`. Records are kept, never overwritten; a re-run adds a new set.
4. The item's fixed checks (the same check kinds as Prompt Duel, shared code) score each output. Predict What the AI Will Say outputs are labeled by the reviewer with the option they match, with checks pre-filling the label where they can.
5. Thresholds decide pass or reject:

| Type | Passes when |
|---|---|
| Pick the Better Prompt | Correct option passes the checks in ≥ 80% of its runs; every other option in ≤ 40% |
| Build the Prompt | Assembled correct prompt ≥ 80%; prompt from the main distractor chips ≤ 40% |
| Predict What the AI Will Say | Correct option matches ≥ 70% of runs on **every** pinned model; each distractor ≤ 10% |
| Prompt Duel | Reference good prompt passes all checks in ≥ 80% of runs; each weak prompt fails at least one check in ≥ 60% |

Percentages are over all 10 runs (5 per model) unless the row says per model. Items that miss a threshold are rejected or rewritten, never published with a note.

6. The item stores `verification: { method: "recorded-runs", models: [...], runsPerModel: 5, passRates: {...}, verifiedAt, pipelineVersion }`. The outputs shown to learners ("Here's what each prompt actually got") are picked from the item's own run records, lightly trimmed for length (trims never change meaning; the reviewer sees the full output next to the trimmed one).

**Re-runs:**
- When a pinned model is retired or replaced: `content rerun --model <id>` re-records every item verified on it with the new pinned model. Items that now fail go back to review and are pulled from the next pack.
- At least every 6 months, every recorded-runs item is re-recorded on the current pinned models.
- `content_packs` manifests list the pinned models each pack was verified on.

### Live definitions (Prompt Duel, Teach It Back, Explain)

The backend grades live steps against stored definitions, never against anything the app sends. They are authored one per file in `content/live/prompt-duel/`, `content/live/teach-it-back/`, and `content/live/explain/` (file name = id), and `pnpm bundle-packs` writes the ones that pass verification to `backend/supabase/functions/_shared/content/live.json` and to the app's byte-for-byte copy `ios/LearnApp/Resources/live-content.json`. That file is generated, never hand-edited; CI fails when it is out of date.

- **Prompt Duel goals:** `pnpm content record --live` (or `--id <goalId>`) runs the reference prompt and every weak prompt through the pinned models with the live assistant prompt (`prompt-duel.v2`), the same `<source>`/`<prompt>` layout, the same forced answer schema, and the same `max_tokens`. A goal publishes only when its reference passes every requirement in 80% or more of runs and each weak prompt fails at least one in 60% or more. A goal whose reference prompt fails its own checks is rejected.
- **Fallbacks:** a goal falls back to a Build the Prompt item, and Teach It Back and Explain to a multiple choice item ("pick the best explanation", `06-ai-system.md`). The fallback must exist in `content/exercises`. `pnpm content fallback --id <liveId>` (or `--all`) drafts it from the definition: the key is the reference explanation and the distractors are the stored misconceptions; a duel's Build the Prompt chips come from its reference and weak prompts, with outputs shown from the duel's own recorded runs. Drafts go to a review batch in `content/drafts/`, never straight into packs.
- **Explain** ids are the Spot the Hallucination item they belong to, which must have a made-up claim.
- Teach It Back and Explain use a fixed, stored rubric (tier C), so they need no recorded runs.

### Cited fact checks
- The item's `citationIds` must exist in `content/citations.json`, and each citation has a checked date under 12 months old at publish.
- Token counts in content are produced by a script that runs the provider's tokenizer or token counting endpoint, never typed by hand.
- Prices are never stated as exact numbers in lessons (ratios and habits only), so price changes don't break items.

### Code execution checks (AI for Coding)

Every AI for Coding item runs through automated checks in a **Docker sandbox** (no network, CPU and memory limits, 5 second timeout).

| Type | Checks |
|---|---|
| Predict the Output | Run code, capture stdout. Must equal the stored answer exactly. Distractors must NOT equal the real output. |
| Spot the Bug | Buggy code + test harness: tests must FAIL. Fixed code + same harness: tests must PASS. The diff between buggy and fixed must be on `bugLine` only. Correct fix option must equal the fixed line. Wrong fix options must fail the tests. |
| Spot the Bug (no-bug variant) | Code passes tests. |
| Code Review | Same as Spot the Bug for bug/security verdicts. Security verdicts also checked by a rule (for example, a secret-like string pattern present, unescaped input reaches `innerHTML` or a query). Approve verdicts must pass tests and lint. |

Hand Fix, Build Challenge, and Code X-ray checks moved to Later with those types (in git history).

### Quality gates (all types)
- **Lint (AI for Coding):** ESLint (recommended config + project rules). Code meant to be "correct" must have zero lint errors. Buggy code may only violate the intended rule.
- **Length:** line and character limits for phone display. Sources max 1,500 characters; AI answers in exercises max 6 claims or 120 words.
- **Language:** plain English explanations, max 2 sentences, reading level check (simple heuristic). Copy about model behavior says "most likely" or "usually", never "always" (a lint rule flags "always" and "never" in model-behavior explanations).
- **Dedup:** reject items too similar to existing ones (normalized text hash + embedding similarity, optional).
- **Banned content:** no real API keys (generate obvious fake ones like `sk_test_FAKE123`), no real private people, no real personal data (fake names, emails, and account numbers only, clearly fake). Public figures and published cases only when cited. AI product names (ChatGPT, Claude, Gemini, Copilot) only as examples in text, never as the subject of a lesson about one vendor's buttons or menus.
- **No em dashes** in any learner-facing string.

### Results
- Each item gets `verification: { method, passed, checks: [...], verifiedAt, pipelineVersion }`, plus the recorded-runs fields above where they apply.
- Failed items are dropped and logged with the failing check. Track failure rates per type and hallucination type to improve prompts.

## Step 3: Review

- **100% owner review** (Lean MVP decision, restated in `05-exercise-types.md`). Every item is approved, rejected, or edited in the local review tool before it can be published.
- The review tool shows the exercise rendered roughly as in the app, approve/reject/edit, with keyboard shortcuts. New for the pivot:
  - **Source view:** the source with numbered sentences, each claim's tag next to its sentence, and the automated mismatch hints.
  - **Run view:** for recorded-runs items, every run record grouped by prompt and model, the checks each passed, the pass rates against the thresholds, and the trimmed output that will be shown to learners next to the full one.
  - **Label mode:** for Predict What the AI Will Say, one key press per run to label which option it matches.
  - **Flags queue:** "I think this was graded wrong" flags from tier C exercises, with the learner's answer, the rubric result, and a button to edit the rubric or reference.
  - **Re-run queue:** items that failed after a pinned model change.
- An edit after verification sends the item back through verify (and `record`, if a prompt changed) before it can be approved.
- Built as `pnpm content review` (local, 127.0.0.1 only). Generated items wait in review batches in `content/drafts/<batchId>.json` with a decision per item; approved items move into `content/exercises/static/`, the only folder packs are built from. The flags queue arrives with live grading flags.
- Every item records `reviewedBy` and `reviewedAt`.

## Step 4: Publish

- Items for a unit are bundled into a **content pack**: `packs/s03/v3.json`, plus a manifest with version, item counts, and checksum.
- Run records are not shipped; only each item's chosen display outputs are.
- Uploaded to Supabase Storage (public read, signed URLs not required since content is not sensitive).
- `content_packs` table records the latest version per unit. The app checks the manifest and downloads new versions in the background.
- The first unit(s) are also bundled in the app binary so onboarding works offline.
- Built (issue #38): `pnpm content publish [--unit u03] [--dry-run]` uploads the bundled packs (the same files `pnpm bundle-packs` writes) to the `content-packs` bucket and records them in `content_packs`, plus retired item ids in `content_retired_items`. It refuses stale packs and any item that fails verification, and never overwrites a published version. On launch the app calls `GET /content/manifest`, downloads every newer pack, checks its checksum and that it decodes, and saves it to its pack cache; the new content shows on the next launch, and a broken download leaves the bundled pack in place.

## Pool sizing

- Target per unit (where the unit uses the type): 30 to 50 Spot the Hallucination, 20 to 30 Predict What the AI Will Say, 15 to 25 Pick the Better Prompt. AI for Coding: 25 to 50 Spot the Bug, 15 Code Review, 30 Predict Output.
- A learner should rarely see a repeat. The app tracks seen item ids and serves unseen ones first.
- Every `live` lesson step (`promptDuel` with `goalId`, `teachItBack` with `exerciseId`, `explain` with `itemId`) must carry a `fallbackId` that names a static exercise in the same unit. Building packs (`pnpm bundle-packs`, checked in CI) rejects a lesson that breaks this (issue #75).
- If a learner exhausts a pool, seen items come back, oldest first. There is no live-generated fallback: items without a reviewed key never reach learners (see `06-ai-system.md`).
- The Daily Catch draws from the same verified pools and never repeats an item within 12 months.

## Cost estimate

Generation (strong model, Batch API): a unit of about 120 generated items costs roughly $1 to $5 depending on the model, as before.

Recorded runs for a typical prompting unit, with 25 Pick the Better Prompt items (3 options), 15 Build the Prompt items (2 prompts), 25 Predict What the AI Will Say items, and 8 Prompt Duels (3 reference prompts):

| | Prompts | Runs (×10) | Tokens (about 400 in, 300 out per run) |
|---|---|---|---|
| Per unit | 75 + 30 + 25 + 24 = 154 | 1,540 | ~0.6M input, ~0.5M output |

At the Haiku 5.5 Batch API price ($0.05 input, $0.25 output per million), the Haiku half costs about $0.08 per unit. Assume the second provider's small model costs up to 5 times that: well under $1 per unit for both models, and under $10 for all 12 launch units including the 6-month re-runs and rejected drafts. Generation remains the bigger cost, and all of it fits easily in the $100/month budget. Check both providers' current prices before running (prices are in config).
