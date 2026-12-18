# Spark store choices

Issue #85. Docs were silent on these, so the simplest option was picked:

- **Entry points built:** the Home Sparks pill opens the store. `OutOfSparksSheet` shows "Get Sparks" when its caller passes `onGetSparks` (the live exercise views wire it). The Profile Sparks card does not exist yet.
- **"Balance rose" means above the balance read just before the purchase**, polled every 2 seconds for 30 seconds. After that the store says the Sparks are on the way; the next app open picks them up.
- **Without a RevenueCat key** (local StoreKit testing) packs can be bought but nothing is credited, because only the webhook credits Sparks. The store then ends with "on the way".
- **Success copy:** "Your Sparks are here." (S41 gives no copy for it).

Confirm or change.
