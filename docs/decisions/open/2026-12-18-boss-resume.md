# Resuming a boss level after quitting

Picked the simplest option that fits the docs, for issue #80 ("Resume mid-boss after quitting").

- **Who resumes.** Paid learners in a normal run. The free preview is never saved (S33), and a replay of a beaten boss level starts from the top.
- **Where it resumes.** On the first step not yet moved past. A step answered but not continued (result banner still showing) is played again.
- **No prompt.** Opening the boss level again goes straight to the saved step, with the progress bar showing the steps already done. There is no "Resume or start over" choice.
- **Kept on the device only** (`BossRunStore`, UserDefaults), until the boss level is finished. Account deletion and "Start over" clear it; sign out keeps it with the rest of the device progress. The server's `boss_steps_passed` still comes from finished runs only.
- **Content changes.** If the boss level's steps changed since the run was saved, the run starts over.

Confirm or change.
