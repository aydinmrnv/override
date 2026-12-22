# Daily Catch clock after leaving

Issue #306. S35 already says leaving does not reset the timer. Choices made while building it:

- **The clock is wall time from the first view.** It runs while the app is closed. Wrong taps are kept too.
- **It stops at 60:00.** The backend refuses times over one hour, so a catch after that counts as one hour and still gets a rank.
- **The today card says "Keep playing"** while a run is in progress, instead of "Start".

What would change it: wanting a pause (for example when a call comes in), or a rule that a run ends as "got away" after some time.
