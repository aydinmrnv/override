# Explain endpoint choices

Issue #74, PR 179. Explain definitions (question, optional context with the source and the AI answer, the stored explanation as reference, key ideas, misconceptions) sit in the backend `live.json` under `explain`, keyed by the hallucination item's id, with one sample (`sh_u05_0001`); #171 moves them to pipeline output generated from each Spot the Hallucination item. The endpoint keeps its old path, `/ai/explain-bug`, like the other internal names. Confirm or change.
