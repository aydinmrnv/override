# Daily Catch in the app

Issue #49. Choices made while building S34 to S37:

- **Offline first.** The app computes today's puzzle from the bundled `daily-catch.json` (same rules as the backend) and plays it from the bundled content packs. The backend's day wins when it answers. Results are saved on the device and posted later; a result older than yesterday stays local.
- **XP is local.** A catch gives 20 XP once per day through `ProgressStore.recordBonusXP` (reason `daily_bug`). It never counts toward the daily goal or the streak. It reaches the server with progress sync.
- **Archive is local too.** Paid learners play any past day from the bundled schedule, untimed, with no XP and nothing posted. `GET /daily-bug/archive` is not called yet.
- **Share link.** The share text ends with the website URL when it is set; the App Store URL replaces it once the app is live.
- **Share card size.** 360 x 450 points rendered at 3x (1080 x 1350 pixels).

What would change it: progress sync (#31) landing, or an App Store URL.
