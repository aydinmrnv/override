# Owner test plan (before launch)

Goal: play the app like a learner for a week or two and decide if it is genuinely useful. Launch-facing work (App Store submission, marketing) waits until this is done.

## 1. Run it

You need a Mac with Xcode 26.

1. `git pull` on `main`, then open `ios/Learn.xcodeproj`.
2. Pick the **LearnApp** scheme and an iPhone simulator (any iPhone on iOS 26).
3. Optional, to try the paywall: Product, Scheme, Edit Scheme, Run, Options, StoreKit Configuration: `Products.storekit`.
4. Press Run (Cmd R).

No secrets or backend are needed. Without them the app runs as a guest: lessons, hearts, XP, streaks and the bundled content all work offline, live AI steps use their stored fallbacks, and Sparks show nothing.

**On your own iPhone** (best for real daily use): plug it in, select it as the run destination, then in the LearnApp and LearnWidgets targets, Signing & Capabilities, pick your team. A free Apple ID team cannot sign the Sign in with Apple capability: remove it from the target locally (do not commit that), or use a paid developer account. A free team's install also expires after 7 days; just run again.

## 2. Tester tools

Debug builds only. Profile tab, bottom section **Tester tools**:

- **Log feedback**: opens a new GitHub issue with the feedback form.
- **Replay onboarding**.
- **Refill hearts** and **Use up all hearts** (to see the out-of-hearts sheet).
- **Skip ahead 1 day**: moves the app clock forward a day, to test streaks, freezes and heart refills without waiting. **Back to real time** undoes it.
- **Start over**: wipes progress, hearts and onboarding.

## 3. What to check

Do one pass of each, then just use it daily.

**Onboarding**
- [ ] Welcome to first puzzle in under 60 seconds.
- [ ] The first puzzle makes sense without help and feels like a hook.
- [ ] Questions (how often, what for, daily goal), notification primer, "Continue as guest", paywall "Continue for free".

**Unit 1: What the AI is actually doing**
- [ ] Both lessons play to the end. Teach cards are short and clear.
- [ ] Every right answer is really right, every wrong answer really wrong. Note any key you disagree with.
- [ ] You learned something you would actually use next time you prompt an AI.

**Hearts**
- [ ] A wrong answer costs one heart; you never lose a heart on a judgment call.
- [ ] At zero hearts the out-of-hearts sheet shows (with "Practice without hearts" once you have finished a lesson).
- [ ] After Skip ahead 1 day, hearts are full again.

**XP and streak**
- [ ] Lesson complete shows XP; replay gives half.
- [ ] Meeting the daily goal starts or extends the streak.
- [ ] Skip a day without a lesson: the streak breaks (or a freeze covers it, if you have one).

**Path**
- [ ] Next lesson unlocks after each one. Checkpoint and boss level at the end of a unit.
- [ ] Units 2 and 3 feel like a natural next step.

**Usefulness (the real question)**
- [ ] Would you open it tomorrow without a reminder?
- [ ] After 3 days, are you prompting differently anywhere else?
- [ ] What would you pay for, and what feels like filler?

Also try dark mode and the largest text size (Settings app, Accessibility, Display & Text Size) once.

## 4. Log feedback

One issue per finding, from **Log feedback** in the app or [the issue form](https://github.com/aydinmrnv/override/issues/new?template=tester-feedback.yml). Each gets the `tester-feedback` label, so Claude can pick them up and fix them in small PRs.
