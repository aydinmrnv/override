# Recorded-runs runner: choices the docs left open

Picked the simplest option where docs are silent (issue #135).

- **Build the Prompt prompts:** chips are phrase fragments, so a prompt is its chips in slot order joined by spaces. The key prompt uses the first accepted chip of every slot (optional slots included). The "main distractor" prompt is every chip no slot accepts, leaving out `never` chips unless they are the only distractors.
- **Predict What the AI Will Say:** user and source spans are what the person sends, ai spans are earlier AI replies. Items with `requiresTools` can't be recorded yet (no tool-enabled runs), so the runner refuses them.
- **Re-runs:** a re-run adds a new set and keeps the old one. Verification scores only the newest set per model and option, and only runs on the current pinned models, so replacing a pinned model fails every item until `pnpm content rerun --model <old>` records it on the new one.
- **Small jobs:** fewer than 20 requests for one model go through the sync API (full price, seconds) instead of the Batch API (half price, minutes to hours). `--sync` forces sync.
- **Budget per run:** `max_tokens` 800 and default temperature.
- **Dry runs:** `--dry-run` sends nothing and prints the estimated cost. `--fixtures` stores canned outputs marked `source: "fixture"`, and verification rejects those, so fixture runs can never publish.
- **Pinned models:** `claude-haiku-5-5` and `gemini-2.5-flash-lite`, the same ones the backend uses live, with prices in `pipeline/src/runs/models.ts` (override with `PINNED_MODELS_JSON`).

Confirm or change.
