# Accessibility pass: an automated audit in CI

For #53. No Mac was available to the session, so the pass is automated and repeatable instead of one manual sweep.

- **What runs.** A new UI test target, `LearnAppUITests`, calls Xcode's `performAccessibilityAudit()` on onboarding welcome, Learn, Daily, Profile, the first lesson's start card, and its first step, once at the default text size and once at the largest accessibility size. The audit checks contrast, missing labels, hit regions, Dynamic Type support, clipped text, and traits.
- **Strict.** Any finding fails CI, so new screens can't regress. Each finding is printed with an `A11Y-AUDIT` prefix and shows up in the CI log. `knownIssues` in the test can list findings from system UI we can't change (none so far).
- **Test hooks.** Debug builds read `-UITestResetOnboarding` and `-UITestSkipOnboarding` launch arguments to start from a known screen. Release builds ignore them.
- **Still manual.** VoiceOver through a whole lesson, the paywall, and Reduce Motion are not covered by the audit. Check them by hand on a device before launch.

Confirm or change.
