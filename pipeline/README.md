# Content pipeline

TypeScript CLI that verifies exercise content by actually running it. See [docs/07-content-pipeline.md](../docs/07-content-pipeline.md) for the full design. This is the M1 skeleton: verification only, no AI generation yet.

## Setup (Mac)

1. **Node 22+** and **pnpm** (`brew install node pnpm`, or `corepack enable`).
2. **Docker Desktop** for Mac: install from docker.com, open it once, and leave it running. The pipeline runs learner-facing code in a `node:22-alpine` container and pulls the image on first use.
3. Install dependencies:

   ```bash
   cd pipeline && pnpm install
   ```

No API keys or secrets are needed to verify. Recording real model runs (below) needs `ANTHROPIC_API_KEY` and `GEMINI_API_KEY` in your shell. Never commit them.

## Commands

Run these from the repo root or from `pipeline/`:

```bash
pnpm content verify --path content/exercises
```

```bash
pnpm content verify --path content/exercises --write
```

- `--path` takes a JSON file or a directory (searched recursively). Each file holds one exercise item, or an array of items.
- `--write` writes a `verification` block (`passed`, `checks`, `verifiedAt`, `pipelineVersion`) back into every item. Without it, files are never changed.
- The exit code is non-zero if any item fails.

> The script is named `content`, not `pipeline`, because pnpm 12 has a built-in `pipeline` command that takes precedence over a script with that name.

From `pipeline/`:

```bash
pnpm test
```

```bash
pnpm typecheck
```

```bash
pnpm schemas
```

`pnpm schemas` regenerates the JSON Schema files in [`/schemas`](../schemas) from the zod schemas in `src/schemas.ts`. A test fails if they are out of date. Cross-field rules (for example `answerIndex` must point at an option) live only in zod, since JSON Schema can't express them.

Tests that need Docker are skipped automatically when the Docker daemon isn't running. Everything else runs without Docker or network.

## Recorded runs

Items whose key depends on model behavior (Pick the Better Prompt, Build the Prompt, Predict What the AI Will Say) are verified against real outputs from the pinned models (docs/07-content-pipeline.md, "Recorded runs").

```bash
pnpm content record --unit u03 --dry-run       # what would be sent, estimated cost, no keys needed
pnpm content record --unit u03                 # 5 runs per prompt on each pinned model
pnpm content record --id pbp_u03_0004          # one item (repeat --id for more)
pnpm content rerun --model gemini-2.5-flash-lite   # re-record every item that has runs on a retired model
pnpm content verify --path content/exercises --write
```

- Runs go to `content/records/<itemId>.json`: the exact messages sent, every output, token usage, and cost per run. Re-runs add a new set and keep the old one; verify scores only the newest set on the current pinned models.
- 20 or more requests for one model go through the provider's Batch API (50% off, can take a while); smaller jobs use the sync API. `--sync` forces sync.
- The command prints cost per model and in total. Pinned models and prices live in `src/runs/models.ts`; override them with `PINNED_MODELS_JSON` (same shape) when a model or price changes.
- `--fixtures <file>` stores canned outputs instead of calling a model (shape: `{ "<itemId>": { "<option>": ["output", ...] } }`, options are `0`, `1`... or `key`, `distractor`, `prompt`). Those runs are marked as fixtures and never pass verification. Tests use this; see `test/fixtures/recorded/`.
- `record` never decides pass or fail. `verify` scores the records with each item's fixed checks against the thresholds.
- Predict What the AI Will Say outputs need a reviewer label before they can pass.

## Generation

```bash
pnpm content generate --unit u06 --count 40 --dry-run   # plan and estimated cost, no key needed
pnpm content generate --unit u06 --count 40             # needs ANTHROPIC_API_KEY
```

Drafts Spot the Hallucination items from `content/generation/specs/<unit>.json` with the strong model (structured output, Batch API for 20 or more). Each draft is verified (source tags, schema, links, length, no em dashes) and written to a review batch in `content/drafts/`. Items that fail are logged in the batch's `failed` list and can never be approved. `--fixtures <file>` uses canned drafts instead of the model (see `test/fixtures/generation-drafts.json`).

## Publish

```bash
pnpm content publish --dry-run          # what would be uploaded
pnpm content publish                    # needs SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY
pnpm content publish --unit u03
```

Uploads the bundled packs to the `content-packs` Storage bucket (`packs/<unit>/v<n>.json`) and records them in `content_packs`; apps fetch `GET /content/manifest` on launch, download newer packs, and show them on the next launch. Run `pnpm bundle-packs` and commit first: publishing refuses stale packs, re-verifies every item (no bypass), and never overwrites a published version.

## Review

```bash
pnpm content review                         # http://127.0.0.1:4321/
pnpm content review --batch <id> --move     # move a batch's approved items into content/exercises/static
```

Every generated draft is reviewed (100%, docs/07 Step 3). The tool lists the batches in `content/drafts/`, renders each item roughly as the app does (source sentences next to each claim's tag, options with the key marked, slots and chips), and shows its verification and any review hints. Keys: `j`/`k` next and previous, `a` approve, `r` reject, `u` back to pending, `e` edit the JSON (saving re-runs verification and puts the item back to pending), `m` move approved items into content. An item that fails verification can't be approved. Decisions are saved in the batch file with who and when; moved items get `reviewedBy` and `reviewedAt`.

"Recorded runs by unit" opens the run view for a unit's recorded-run items in `content/exercises`: every current output by model and prompt, and label mode for Predict What the AI Will Say (`0` to `3` label the focused output, `n` none, `[` and `]` move). Labels are written to the record file.

The server listens on 127.0.0.1 only. Reviewer name: `REVIEWER`, else `git config user.name`.

## Live definitions

Prompt Duel goals, Teach It Back items, and Explain steps live in `content/live/<kind>/<id>.json`. `pnpm bundle-packs` verifies them and writes the passing ones to `backend/supabase/functions/_shared/content/live.json` and the app's copy `ios/LearnApp/Resources/live-content.json` (it prints why any are held). Prompt Duel goals need recorded runs first: `pnpm content record --live`. Never edit `live.json` by hand; `pnpm test` fails when it is stale. Backend tests use `live.sample.json` instead.

Every live definition needs a static fallback. `pnpm content fallback --id <liveId>` (or `--all` for every definition missing one) drafts it into a review batch in `content/drafts/` and points the definition at it. `pnpm content verify --path content/lessons` checks that every live lesson step names a definition and a fallback in its unit.

## Bundled content packs

```bash
pnpm bundle-packs
```

Builds one pack per unit from `content/` (units, lessons, exercises) into `ios/LearnApp/Resources/ContentPacks`, plus `content-manifest.json` with each pack's version, item count, and SHA-256 checksum. A unit's version goes up only when its pack changes. Run it after editing anything in `content/` and commit the result. `pnpm bundle-packs --check` exits non-zero if the bundled packs are out of date, and `pnpm test` fails in that case too.

## What `verify` checks

**Every item**

| Check id | Rule |
|---|---|
| `schema` | Matches the envelope and payload schema for its type ([docs/12-data-models.md](../docs/12-data-models.md)). Unknown fields are rejected. Types without a verifier yet fail, so nothing unverified can be published. |
| `explanation-length`, `altExplanation-length` | At most 2 sentences. |
| `links` | Every `basedOn` URL returns HTTP 200 (after redirects). |
| `unique-id` | No two items in the run share an `id`. |

**Predict the Output**

| Check id | Rule |
|---|---|
| `runs` | Code runs in the sandbox and finishes. |
| `output-matches-answer` | Real stdout equals the stored correct option exactly. |
| `distractors-differ` | No other option equals the real output. |
| `options-unique` | No two options are the same. |
| `line-length` | Code lines and option lines: warn above 38 characters, fail above 48. |
| `code-lines` | Warn above 12 lines of code. |

How the real output is read: stdout with the one trailing newline from the last `console.log` removed, compared character for character. If the code throws before printing anything, the output is the option `Error`. Code that prints and then throws has no single right answer, so it fails.

**Tap the Line**: `line-length` on code lines. Answer line bounds and duplicates are schema rules.

## Sandbox

`src/sandbox.ts` runs each snippet with `docker run`:

- `--network none`: no network at all.
- `--cpus 0.5`, `--memory 128m` (no swap), `--pids-limit 64`.
- `--read-only` root filesystem; only a 16 MB `/tmp` tmpfs is writable.
- `--cap-drop ALL`, `no-new-privileges`, runs as the unprivileged `node` user.
- 5 second limit, enforced inside the container (`timeout -s KILL`, with `--init` so the kill can land) plus a host-side backstop that kills the container.
- Code goes in over stdin; nothing from the host is mounted. stdout and stderr are capped at 64 KB each.

## Link cache

Successful link checks are cached in `pipeline/.cache/links.json` (git-ignored) for 7 days. Failures are never cached, so a broken link is re-checked on every run. Delete the file to force a full re-check.

## Layout

```
src/
  cli.ts             CLI entry
  schemas.ts         zod schemas (shared shapes)
  export-schemas.ts  writes /schemas/*.schema.json
  sandbox.ts         Docker runner
  records.ts         run record files and which runs count
  runs/              recorded-runs runner: pinned models, prompts per item, providers, runner
  verify.ts          per-item orchestration, file loading, --write
  checks/            individual checks
test/                vitest suites
test/fixtures/       items that must fail (wrong answer, network, infinite loop...)
```
