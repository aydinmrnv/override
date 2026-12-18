# Code Review view: choices where docs were silent

Picked the simplest option that fits the docs, for #23.

- **Payload.** As in `12-data-models.md` (`prTitle`, `prDescription`, `code`, `verdict`, `problemLines`), plus an optional `fileName` for the label S23 shows. `problemLines` may be left out for `approve`. An item whose key can't be right (a problem verdict with no line, Approve with lines, a line outside the code) fails to decode and is skipped.
- **Grading.** The verdict must match; for every verdict but Approve, the selected lines must be exactly the problem lines. Lines tapped before switching to Approve are ignored.
- **Description.** Starts at 3 lines; descriptions over 120 characters get "Show more".
- **No content yet.** Unit 12 has no `cr` items. They need the pipeline's code execution verification (Docker), and `pipeline/src/schemas.ts` has no `codeReview` payload schema yet. Both come with the first Code Review items.

Confirm or change.
