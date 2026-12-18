# Spot the Hallucination generation: choices the docs left open

Picked the simplest option where docs are silent (issue #25).

- **Model:** `claude-sonnet-5-5` through the Batch API (20 or more requests), at $2 / $10 per million tokens before the 50% batch discount. Override with `GENERATION_MODEL_JSON`.
- **Specs:** `content/generation/specs/<unit>.json` holds the unit's concepts, difficulty, hallucination types, `noneShare` (default 1 in 5 all supported), `basedOn`, and authored sources (1,500 characters at most). `u06` has the first spec.
- **One made-up claim per item** for now. "Two hallucinations" on harder levels can come later.
- **Steps by difficulty:** 1 is Find only, 2 adds Diagnose, 3 adds Fix (Fix keys need cited guidance in `basedOn`).
- **Sentence splitting:** a sentence ends at `.`, `!`, or `?` followed by a capital letter, except after `e.g.`, `Dr.`, and similar.
- **Name and number mismatches** between a supported claim and its cited sentence are a review hint (`_reviewHints` on the draft), not an automatic reject, since the docs say the reviewer clears them. The review tool shows them and removes the field on approval.
- **Spot the Bug and Code Review generation** stay with Unit 12 work, as the pivot note on the issue says.

Confirm or change.
