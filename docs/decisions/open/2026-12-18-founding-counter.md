# Founding counter choices

Issue #87. Docs were silent on these, so the simplest option was picked:

- **The offer ends at 0 spots only.** "First 500 buyers or launch week" has no end date stored anywhere, so the launch window ends when Aydin makes `standard` the current offering in RevenueCat. An end date could be added to `/founding-remaining` later.
- **The count line is a native strip above the RevenueCat Paywall** ("312 of 500 founding spots left"), shown only with the `founding` offering. The StoreKit fallback paywall sells subscriptions only, so it has no strip.
- **Unknown count (offline or error):** the paywall shows the dashboard's current offering and no strip; the website hides the counter.
- **A spot is taken** by a production founding purchase that is not refunded, including one whose account was deleted. Sandbox and TestFlight purchases never count.

Confirm or change.
