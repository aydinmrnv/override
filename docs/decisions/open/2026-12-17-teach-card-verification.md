# Teach card verification

Picked the simplest option where docs are silent (PR 168). The pipeline checks teach cards as cited facts: they need at least one `basedOn` source with a working link, a body of 3 sentences or fewer (`05-exercise-types.md` says 2 to 3 short sentences), and code lines within the usual length limits. A card can be shorter than 2 sentences. The iOS `LessonStep` also decodes the pivot steps `learnIdea` and `fixFollowUp`, and still reads the old `learnByHand` and `fixByHand`. Confirm or change.
