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
  "id": "t1-u2",
  "trackId": "t1",
  "title": "Values and variables",
  "concepts": ["variables", "reassignment", "types"],
  "basedOn": [{ "label": "MDN: Variables", "url": "https://developer.mozilla.org/en-US/docs/Learn_web_development/Core/Scripting/Variables" }],
  "lessonIds": ["t1-u2-l1", "t1-u2-l2"],
  "checkpointLessonId": "t1-u2-cp"
}
```
(Verify every `basedOn` URL resolves before publishing; the pipeline checks links.)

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

`language` is required for every type that shows code. Types with no code (`sortIt`, `pickTheFile`) omit it, so `language` is optional in the envelope. The app's current envelope decoder still requires it; making it optional there is part of implementing those types (see open questions 29 and 30 in `00-decisions.md`).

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
`files`: unique relative paths (max 15, max 4 folders deep, no leading `/`, no `..`, no empty segments, each path segment at most 32 characters), shown as a tree in the given order with folders built from the paths. `answerFiles`: 1 to 3 unique zero-based indices into `files`, and at least 2 files are not answers. `rootName` is the label of the top folder (optional, default "project"). Pick the File uses the common envelope without `language` (see the note under the envelope).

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
| `profiles` | `id (uuid, = auth.users.id)`, `display_name`, `experience_level`, `goal`, `daily_goal_minutes`, `timezone`, `reminder_time`, `reminder_auto (bool)`, `created_at` |
| `lesson_progress` | `user_id`, `lesson_id`, `completed_at`, `xp`, `accuracy`, `is_replay` |
| `unit_progress` | `user_id`, `unit_id`, `checkpoint_passed_at`, `tested_out (bool)`, `boss_steps_passed` |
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

## Spark reasons (enum)
`daily_grant`, `monthly_grant`, `purchase`, `referral_inviter`, `referral_invitee`, `streak_bonus`, `unit_complete`, `spend_pool`, `spend_prompt_duel`, `spend_teach_back`, `spend_explain_bug`, `spend_build`, `refund`, `admin_adjust`.
