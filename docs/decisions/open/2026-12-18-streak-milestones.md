# Streak milestone screen and Sparks

Issue #90. S46 shows after lesson complete (or a passed checkpoint) when the streak reaches 7, 30, or 100 days, with the share card (S48). The screen only shows the reward: the Sparks (+20, +50, +150) are granted by the server inside `sync_progress` when the synced streak reaches the milestone, once per account (ledger ref `streak-<days>`), so a client can't claim them without the streak. The balance updates after the next progress sync.

Open: the screen shows the Sparks right away, while a learner who is offline gets them only when the lesson syncs. Streak freezes at 7 and 30 days stay as the device and server streak rules already apply them.
