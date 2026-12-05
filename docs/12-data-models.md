# Data models

Source of truth for shapes. Backend uses zod schemas generated from/consistent with these, iOS mirrors them as `Codable` structs. Field names are camelCase in JSON. Database columns are snake_case.

## Content

> **Ids (decided 2026-12-03):** units `u01` to `u12` (since the 2026-12-04 unit graph in `04-curriculum.md`), lessons `u01-l01`, checkpoints `u01-cp`, boss levels `u01-boss`, exercises `<prefix>_u01_0001`. The examples below still use the older `t1-u2` style ids; new content uses the new scheme. Prefix table in `18-lesson-plan.md` (until #110 rewrites it, the list below is complete).

**Type prefixes** (`type` field in parentheses): `tc` (`teachCard`), `po` (`predictOutput`), `ttl` (`tapTheLine`), `fb` (`fillBlank`), `ord` (`orderSteps`), `mc` (`multipleChoice`), `pbp` (`pickBetterPrompt`), `srt` (`sortIt`), `ptf` (`pickTheFile`), `stb` (`spotTheBug`), `cr` (`codeReview`), `pd` (`promptDuel`), `bc` (`buildChallenge`), `tib` (`teachItBack`), `xr` (`codeXray`), and `hf` (`handFix`, Later). Example: `srt_u02_0001`.

### Track
```json
{ "id": "t1", "title": "Foundations", "summary": "How code works", "order": 1, "isFree": true, "unitIds": ["t1-u1", "t1-u2"] }
```

### Unit
```json
{
  "id": "u05",
  "trackId": "t1",
  "title": "Save points: Git",
  "concepts": ["commits", "diffs", "branches"],
  "basedOn": [{ "label": "Pro Git: Git Basics", "url": "https://git-scm.com/book/en/v2/Git-Basics-Getting-a-Git-Repository" }],
  "lessonIds": ["u05-l01", "u05-l02"],
  "checkpointLessonId": "u05-cp",
  "prerequisites": ["u04"],
  "skippableBy": ["shipper"]
}
```
(Verify every `basedOn` URL resolves before publishing; the pipeline checks links.)

**Unit graph fields** (added 2026-12-04, issue #109; values per unit are in `04-curriculum.md`, "Launch unit graph"):
- `prerequisites`: unit ids this unit builds on, in the order they should be suggested. Empty array for none. Used for the struggling suggestion (`19-screens.md`, S56) and content review, never as a lock. Every id must be an earlier unit on the path.
- `skippableBy`: learner profiles (`starter`, `builder`, `shipper`) that get this unit offered as a quick check. Empty array for none. The learner's start unit is the first unit on the path whose `skippableBy` does not list their profile, so for each profile the units that list it must come first on the path, with no gaps (pipeline check). A unit with a non-empty `skippableBy` needs at least 5 static graded items in its checkpoint (the quick check draws 5 of them, S54).
- Both fields are required in new content. A missing field decodes as an empty array, so older packs still load.

### Lesson
```json
{
  "id": "t1-u2-l5",
  "unitId": "t1-u2",
  "title": "Catch the AI",
  "step": "checkAI",                 // learnByHand | directAI | checkAI | fixByHand | checkpoint | boss
  "estimatedMinutes": 5,
  "exercises": [
    { "kind": "static", "id": "ex_8f2a" },
    { "kind": "pool", "pool": "spotTheBug", "concept": "variables", "difficulty": 1 },
    { "kind": "teachCard", "id": "tc_u01_0003" },
    { "kind": "live", "type": "promptDuel", "goalId": "goal_counter_reset", "fallbackId": "pd_u01_0002_fb" }
  ]
}
```

### Common exercise envelope
Every exercise item:
```json
{
  "id": "stb_t1u2_0017",
  "type": "spotTheBug",
  "unitId": "t1-u2",
  "concepts": ["variables"],
  "difficulty": 1,
  "language": "javascript",
  "basedOn": [{ "label": "MDN: const", "url": "..." }],
  "explanation": "const can't be reassigned. Use let when a value changes.",
  "altExplanation": "A const is locked after you set it. Since the score goes up, it needs let.",
  "verification": { "passed": true, "checks": ["tests-fail-buggy", "tests-pass-fixed", "lint"], "verifiedAt": "2026-12-01T10:00:00Z", "pipelineVersion": "1.0.0" },
  "payload": { }
}
```

`language` is required for every type that shows code. Types with no code (`sortIt`, `pickTheFile`) omit it, so `language` is optional in the envelope. The app's envelope decoder treats a missing `language` as none (since issue #114, see open questions 29, 30, and 47 in `00-decisions.md`).

### Payloads by type

**predictOutput**
```json
{ "code": ["let a = \"2\";", "let b = 2;", "console.log(a + b);"], "options": ["4", "22", "\"2\"2", "Error"], "answerIndex": 1 }
```

**tapTheLine**
```json
{ "prompt": "Tap the line that makes the counter start at 1.", "code": ["..."], "answerLines": [0] }
```

**fillBlank**
```json
{ "code": ["let total = 0;", "for (let i = 0; i {{0}} items.length; i++) {"], "blanks": [{ "accepted": ["<"] }], "wordBank": ["<", "<=", ">", "=="] }
```

**orderSteps**
```json
{ "prompt": "Put these in order.", "items": ["...", "..."], "correctOrder": [2, 0, 1, 3] }
```

**multipleChoice**
```json
{ "prompt": "...", "options": ["...", "..."], "answerIndex": 0 }
```

**sortIt** (added 2026-12-04, see `05-exercise-types.md`)
```json
{
  "prompt": "Where does each piece live?",
  "groups": ["Frontend", "Backend", "Database"],
  "items": [
    { "text": "Sign up button", "group": 0 },
    { "text": "Password check", "group": 1 },
    { "text": "Saved orders", "group": 2 },
    { "text": "Error message under the email field", "group": 0 },
    { "text": "Sending the welcome email", "group": 1 }
  ]
}
```
`groups`: 2 to 4 unique labels. `items`: 4 to 8, each `text` unique and at most 40 characters, `group` is a zero-based index into `groups`. Every group has at least one item. The app shuffles `items` for display. Sort It uses the common envelope without `language` (see the note under the envelope).

**pickTheFile** (added 2026-12-04, see `05-exercise-types.md`)
```json
{
  "goal": "Change the color of the Sign up button.",
  "rootName": "my-app",
  "files": [
    "package.json",
    ".env",
    "src/App.jsx",
    "src/components/Header.jsx",
    "src/components/SignupButton.jsx",
    "src/lib/api.js",
    "supabase/migrations/001_users.sql"
  ],
  "answerFiles": [4]
}
```
`files`: unique relative paths (max 15, max 4 folders deep, no leading `/`, no `..`, no empty segments, each path segment at most 32 characters), shown as a tree in the given order with folders built from the paths. `answerFiles`: 1 to 3 unique zero-based indices into `files`, and at least 2 files are not answers. `rootName` is the label of the top folder (optional, default "project"), and follows the same rules as one path segment (no `/`, not `.` or `..`, no spaces at either end, at most 32 characters). Pick the File uses the common envelope without `language` (see the note under the envelope).

**pickBetterPrompt**
```json
{ "goal": "A button that counts clicks and resets at 10", "options": ["make a counter", "Make a button labeled Count. Each tap adds 1 to a number shown above it. When it reaches 10, reset to 0."], "answerIndex": 1, "whyBetter": "It says what to show, what happens on tap, and the exact reset rule." }
```

**spotTheBug**
```json
{
  "task": "Add up the price of every item in the cart.",
  "code": ["function cartTotal(items) {", "  let total = 0;", "  for (let i = 1; i < items.length; i++) {", "    total += items[i].price;", "  }", "  return total;", "}"],
  "hasBug": true,
  "bugLines": [2],
  "bugType": "off-by-one",
  "diagnosisOptions": ["Skips the first item", "Adds prices as text", "Never returns", "Loops forever"],
  "diagnosisAnswerIndex": 0,
  "fixOptions": ["  for (let i = 0; i < items.length; i++) {", "  for (let i = 1; i <= items.length; i++) {", "  for (let i = 0; i <= items.length; i++) {"],
  "fixAnswerIndex": 0,
  "fixedCode": ["..."],
  "ai": { "claim": "Trust me, this totals the cart.", "caughtLine": "Ok fine. I skipped the first item." }
}
```

**codeReview**
```json
{
  "prTitle": "Add API call for weather",
  "prDescription": "Fetches the weather and shows it. Works great!",
  "code": ["..."],
  "verdict": "security",            // approve | bug | security | overcomplicated
  "problemLines": [1],
  "explanation": "The API key is in frontend code, so anyone can copy it. Keep keys on a server."
}
```

**handFix** (Later: Hand Fix is cut from launch, see `00-decisions.md`)
```json
{ "code": ["..."], "editableLine": 2, "showBugHighlight": true, "acceptedFixes": ["for (let i = 0; i < items.length; i++) {"], "tests": "/* JS test source run in JavaScriptCore */" }
```

**buildChallenge (definition)**
```json
{
  "id": "bc_signup_email",
  "title": "Signup form",
  "brief": "Build a signup form that rejects invalid emails and shows an error message.",
  "requirements": [
    { "id": "r1", "label": "Has an email input with a label" },
    { "id": "r2", "label": "Shows an error for an invalid email" },
    { "id": "r3", "label": "No error for a valid email" }
  ],
  "testScript": "/* injected JS, reports results via webkit.messageHandlers.results.postMessage */",
  "axeRules": ["label", "button-name", "color-contrast"],
  "sparkCost": 3,
  "maxAttempts": 5
}
```

**teachCard**
```json
{ "title": "Strings and numbers", "body": "Text in quotes is a string, even when it looks like a number. Adding a string and a number joins them.", "code": ["\"2\" + 2  // \"22\""], "glossaryTerm": "string" }
```

**bossLevel** (lesson with `step: "boss"`)
```json
{ "unitId": "u01", "title": "Ship a tip calculator", "freePreviewSteps": 1, "steps": [ { "kind": "live", "type": "buildChallenge", "challengeId": "bc_u01_boss_1", "fallbackId": "bc_u01_boss_1_fb" } ] }
```

**Fallbacks.** Every `live` exercise reference carries a `fallbackId` pointing to a static, verified item (usually `multipleChoice` or `pickTheBetterPrompt` shaped). The app uses it offline, when out of Sparks, or on `DAILY_CAP_REACHED`.

**teachItBack**
```json
{ "question": "Why does this loop never stop?", "code": ["..."], "referenceExplanation": "...", "keyIdeas": ["i never changes", "condition stays true"], "misconceptions": ["the loop is too long"] }
```

## Live AI responses

**PromptDuelResponse**
```json
{ "code": ["..."], "assumptions": ["Reset goes back to 0"], "matchesIntentQuestion": "Did you want it to reset to 0 or 1?", "promptScore": 3, "betterPrompt": "...", "promptVersion": "prompt-duel.v1" }
```

**BuildResponse**
```json
{ "html": "<!doctype html>...", "promptVersion": "build.v1", "attempt": 2, "sparksRemaining": 41 }
```

**TeachItBackResponse**
```json
{ "result": "partial", "missingIdea": "i never changes", "correction": "The loop needs i to grow each time, or the condition stays true forever." }
```

## User data (Postgres)

| Table | Key columns |
|---|---|
| `profiles` | `id (uuid, = auth.users.id)`, `display_name`, `daily_goal_minutes`, `timezone`, `reminder_time`, `reminder_auto (bool)`, `created_at`, plus the setup answers below: `shipped_level`, `git_level`, `ai_tools (text[])`, `build_goal`, `learner_profile`, `tool_family`, `setup_completed_at`. `experience_level` and `goal` (the old onboarding questions) are replaced by the setup answers and dropped by the issue #111 migration. |
| `lesson_progress` | `user_id`, `lesson_id`, `completed_at`, `xp`, `accuracy`, `is_replay` |
| `unit_progress` | `user_id`, `unit_id`, `checkpoint_passed_at`, `tested_out (bool)`, `boss_steps_passed`, `status`, `skip_method`, `skipped_at` (see "Unit progress status" below) |
| `exercise_attempts` | `user_id`, `exercise_id`, `type`, `correct`, `time_ms`, `created_at` |
| `seen_items` | `user_id`, `item_id`, `seen_at` |
| `streaks` | `user_id`, `current`, `longest`, `last_active_date`, `freezes`, `freezes_granted_month` |
| `xp_events` | `user_id`, `amount`, `reason`, `created_at` |
| `spark_ledger` | `id`, `user_id`, `delta (int)`, `reason`, `ref_id`, `created_at` (append-only) |
| `purchases` | `user_id`, `product_id`, `transaction_id`, `original_transaction_id`, `type`, `expires_at`, `status`, `environment`, `revenuecat_event_id` (unique) |
| `entitlements` (view) | computed: `is_paid`, `plan`, `expires_at` |
| `ai_calls` | `id`, `user_id`, `tier (free/paid)`, `use_case`, `provider`, `model`, `input_tokens`, `output_tokens`, `cost_usd`, `latency_ms`, `success`, `prompt_version`, `created_at` |
| `daily_bugs` | `date (pk)`, `item_id` |
| `daily_bug_results` | `user_id`, `date`, `solved`, `time_ms` |
| `referrals` | `inviter_id`, `invitee_id`, `status`, `created_at` |
| `content_packs` | `unit_id`, `version`, `path`, `checksum`, `item_count`, `published_at` |
| `leagues` (V1.1) | `week`, `tier`, `user_id`, `xp` |

## Setup answers and learner profile (profiles)

Added 2026-12-04 (issue #109). Collected by the setup questions (`19-screens.md`, S3) and Redo setup (S57). JSON names are camelCase in `GET /me` and `PATCH /me` (`13-backend-api.md`); the iOS model is `SetupAnswers` plus `LearnerProfile` and `ToolFamily` in LearnKit. All columns are null until setup is done. A signed in learner whose account has null setup answers is sent through S3 after sign in (S1); until then the app treats a null `learnerProfile` as `starter` and a null `toolFamily` as `appBuilder` (S3, "No learner profile yet").

| Column (JSON) | Type | Values | From |
|---|---|---|---|
| `shipped_level` (`shippedLevel`) | text | `never`, `prototype`, `realUsers` | S3 page 1 |
| `git_level` (`gitLevel`) | text | `neverHeard`, `aiDoesIt`, `usesIt` | S3 page 2 |
| `ai_tools` (`aiTools`) | text[] | 1 or more of `chat`, `appBuilder`, `aiEditor`, `terminalAgent`; or exactly `["none"]`. No duplicates. | S3 page 3 (multi-select) |
| `build_goal` (`buildGoal`) | text | `website`, `mobileApp`, `workTool`, `product` | S3 page 4 |
| `learner_profile` (`learnerProfile`) | text | `starter`, `builder`, `shipper` | Derived on the device from the first three answers by the rule table in `19-screens.md`, S3 |
| `tool_family` (`toolFamily`) | text | `appBuilder`, `editorAndTerminal` | Derived on the device from `aiTools` (S3) |
| `setup_completed_at` (`setupCompletedAt`) | timestamptz | | Set by the server on every `PATCH /me` that carries the setup answers |

- The setup answers are written together: a `PATCH /me` that sets one of them sends all six (`shippedLevel`, `gitLevel`, `aiTools`, `buildGoal`, `learnerProfile`, `toolFamily`), see `13-backend-api.md`.
- `learner_profile` and `tool_family` are derived on the device (guest-first and offline) and stored as sent; the server checks the enum values only. The rule lives in one place: the LearnKit `PathPlanner` (issue #113).
- `build_goal` never changes placement at launch.
- The daily goal stays in `daily_goal_minutes` (S3 page 5 and Settings).

## Unit progress status

Added 2026-12-04 (issue #109). A unit has no `unit_progress` row, or a row with `status` null, until it is completed or skipped; in that case its progress comes from `lesson_progress`.

| Column | Values | Meaning |
|---|---|---|
| `status` | null, `completed`, `skipped` | `completed`: the checkpoint was passed after the unit's lessons (normal checkpoint). `skipped`: the unit was skipped by a quick check or by testing out. |
| `skip_method` | null, `quickCheck`, `testOut` | How a `skipped` unit was skipped. Null unless `status` is `skipped`. `testOut` replaces the old `tested_out` flag (still written as `true` for test outs so existing reads keep working; issue #111 may drop it). |
| `skipped_at` | timestamptz | When the unit was skipped. |

- **Status only moves forward:** null to `completed` or `skipped`. Once a unit is `completed` or `skipped` it stays that way (only Reset progress or Delete account clears it). Playing every lesson of a skipped unit later does not change it to `completed`.
- **Path:** `completed` and `skipped` both unlock the next unit (`04-curriculum.md`). Lessons of a skipped unit stay playable; a first play of one is a normal lesson (full XP, hearts as usual), and a lesson completed once is a replay after that.
- **XP, streaks, Sparks** (`14-gamification.md`): a quick check skip gives no XP, no Sparks, and no daily goal or streak credit. A test out gives the normal checkpoint XP (50) and counts like any checkpoint. Skipping never gives the unit complete Sparks (`unit_complete`).
- **Sync:** skips are sent through `POST /progress/sync` as `unitSkips` events (`13-backend-api.md`).

## Spark reasons (enum)
`daily_grant`, `monthly_grant`, `purchase`, `referral_inviter`, `referral_invitee`, `streak_bonus`, `unit_complete`, `spend_pool`, `spend_prompt_duel`, `spend_teach_back`, `spend_explain_bug`, `spend_build`, `refund`, `admin_adjust`.
