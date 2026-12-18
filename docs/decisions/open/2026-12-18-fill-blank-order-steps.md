# Fill the Blank and Order the Steps: choices where docs were silent

Picked the simplest option that fits the docs, for #19.

- **Text or code.** A Fill the Blank item sets `text` (a prompt with `{{n}}` blanks) or `code` (AI for Coding), never both. The optional `prompt` field holds the question; without it the app says "Fill in the blanks."
- **Verification.** Both types are cited facts in the pipeline (a source is required). Fill the Blank items whose blank changes the AI's output should use recorded runs (docs/07-content-pipeline.md); that check waits for the recorded-runs runner (#135), so author those as cited facts or hold them.
- **Pipeline rules.** Placeholders are `{{0}}` to `{{n-1}}`, each once; every accepted token is in the word bank; the bank has a distractor and no repeated tokens; 1 to 4 blanks, 2 to 8 chips. Order the Steps has 3 to 6 distinct steps, every order uses each index once, and the stored order must not already be a right answer, because the pool shows steps in the stored order.
- **Tap behavior.** A chip fills the blank the learner tapped last, otherwise the first empty blank. A used chip leaves a dashed outline in the bank so chips never move under the finger.
- **VoiceOver.** The prompt with blanks reads as one element ("blank 1 of 2, empty") with "Clear blank n" actions, the same as `CodeBlock`. Order the Steps answer steps have "Move up" and "Move down" actions. Drag to reorder (S19, optional) is not built; tap to place and the move actions cover it.
- **Result marks.** After checking, Order the Steps marks each step against `correctOrder`. With an accepted alternative order, a wrong answer can show steps marked wrong that would be right in the alternative; the banner shows the stored order.
- **No content yet.** No lesson uses `fb` or `ord` items yet; unit authors can now fill those slots (Unit 10 lists Order the Steps).

Confirm or change.
