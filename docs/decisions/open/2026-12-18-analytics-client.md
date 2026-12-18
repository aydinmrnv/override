# Analytics client: choices where docs were silent

Picked the simplest option that fits docs/17-operations.md, for #88.

- **No SDK.** The app posts batches to PostHog's `/batch/` endpoint with `URLSession` instead of adding `posthog-ios`. It needs no autocapture, replay, flags, or person profiles, so the SDK would only add surface (CLAUDE.md: prefer Apple frameworks). Events are sent with `$process_person_profile: false` and `$geoip_disable: true`.
- **Off until configured.** With no `POSTHOG_API_KEY` in the xcconfig secrets, nothing is queued or sent. The owner also turns on "Discard client IP data" in the PostHog project settings, because the app can't drop the IP itself.
- **Region.** `POSTHOG_HOST` defaults to US Cloud (`https://us.i.posthog.com`). Switch to `https://eu.i.posthog.com` before the first event if EU is preferred; the region can't move later.
- **No free text, enforced.** Event properties are typed (bool, int, identifier). An identifier with a space, non-ASCII letters, or over 64 characters is dropped before sending, and a test checks every event.
- **Queue.** Batches of 20, sent also when the app goes to the background. Up to 200 events wait in memory while offline; they are lost if the app is closed before a send.
- **Install id.** A random UUID in `UserDefaults`. Deleting the account or starting over as a guest makes a new one.
- **Opt-out** lives in Profile > Privacy ("Share anonymous usage data", on by default), since Profile has no separate Settings screen yet. Turning it off drops anything queued.
- **Wired now:** `app_open`, `onboarding_step` (option keys only), `onboarding_complete`, `lesson_start`, `lesson_complete`, `lesson_quit`, `exercise_answer` (`is_fallback` is false until live AI fallbacks exist), `teach_card_view`, `checkpoint_result`, `boss_step_result`, `hearts_empty`, `paywall_view`, `purchase`, `streak_extended`, `streak_milestone`, `sign_in`, `account_deleted`. A restore that unlocks Pro on an open paywall also logs `purchase`.
- **Not wired yet** (defined in `AnalyticsEvent`, waiting on their features): `ai_request`, `sparks_empty`, `spark_pack_purchase`, `streak_lost`, `streak_freeze_used`, `daily_bug_complete`, `share_tap`, `notification_open`.
- **Dashboards** need the owner's PostHog project. The funnels to build are in docs/17-operations.md: onboarding (`app_open` with `is_first_open`, `onboarding_step` step `first_puzzle`, `onboarding_complete`), first lesson (`lesson_start` then `lesson_complete`), paywall (`paywall_view` then `purchase`), and day 1 / day 7 retention on `app_open`.

Confirm or change.
