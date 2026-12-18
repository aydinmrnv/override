# Offline notes and extra haptics: choices where docs were silent

Picked the simplest option that fits docs/11-design.md, for #54.

- **What needs a connection.** Lessons, checkpoints, and boss levels never do (packs are bundled, progress queues on the device). Sign in, restore, purchases, Sparks, and live AI do.
- **Offline note.** A `NetworkMonitor` (`NWPathMonitor`) drives a calm one-line `OfflineBanner` at the top of Learn ("Lessons still work, and your progress saves on this device.") and Profile ("Signing in, restoring, and buying need a connection."). No blocking alert, no retry button: everything retries by itself when the app is back online or returns to the foreground.
- **No dead ends found.** The other error states already had a way out: lesson unavailable (Close), out of hearts and out of Sparks sheets, sign in and account deletion errors, the onboarding paywall ("Continue for free"), and the RevenueCat paywall (its own close button).
- **Haptics added.** A light impact when a lesson opens from the path, and an error buzz when the out of hearts sheet opens. Both go through `Haptics`, so the Profile toggle turns them off. `haptic(_:trigger:when:)` plays only on the change that matters.

Confirm or change.
