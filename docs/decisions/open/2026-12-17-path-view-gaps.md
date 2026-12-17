# Path view: lessons not in the build, checkpoint and boss nodes

Choices made for the path view (issue #28, docs/19-screens.md S8), where the docs are silent:

- **Lessons not in the bundled packs yet** (units list 6 lessons, not all are authored) show as "coming soon" nodes (clock glyph, dashed border, popover "Coming soon."). They never block the lessons after them, so a learner can always move forward through what exists.
- **Checkpoint and boss nodes** are drawn after each unit's lessons but stay "coming soon" until their screens exist (checkpoints #65, boss levels #89). They don't block progress.
- **Unlocking:** lessons unlock one at a time in path order across units. Completed lessons stay complete anywhere on the path.
- **Lesson start card** shows title, "Lesson n of total", and minutes. The exercise type labels and the Sparks hint from S9 wait for live AI steps in lessons.
- **Unit numbers** come from unit id order (u01 is Unit 1).
- **Zigzag** straightens out at accessibility text sizes.

Change any of these by editing `PathModel` (pure, covered by `PathModelTests`).
