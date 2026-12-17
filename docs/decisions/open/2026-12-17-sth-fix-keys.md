# Spot the Hallucination: how Diagnose and Fix steps are verified and played

Picked the simplest option where docs are silent.

- **Play:** one item runs its steps in order, Find, then Diagnose, then Fix. Diagnose and Fix appear only when the item stores their options and has a made-up claim, so difficulty ramps through content. The first wrong step ends the item and is its one result (one heart at most, tier A). A correct item is one result too.
- **Diagnose keys** follow from the source tags and the hallucination taxonomy, so the existing `source-tags` check and the reviewer cover them. Options must be distinct.
- **Fix keys** say which follow-up repairs the answer. That is model behavior, so the pipeline requires a cited source (provider guidance such as asking for a supporting quote per claim) for any item with `fixOptions`. Units 6 and 7 already author Fix steps this way. Once the recorded-runs runner (#135) covers follow-ups, Fix keys could move to recorded runs like Pick the Better Prompt follow-up mode.
- Unit 1 ships Diagnose on its two difficulty 2 items and no Fix step yet.

Confirm or change.
