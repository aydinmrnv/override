# Monetization

## Principles

- **Generous free plan.** Anyone can learn the core curriculum for free. Paid unlocks more live AI practice, speed, and depth.
- **Never block mid-lesson.** Paywalls appear at natural moments, never in the middle of an exercise.
- **Cheap.** Override is the most affordable serious option. Prices can rise later for new users once there is traction.
- **All digital purchases through Apple IAP**, handled by **RevenueCat** (decided 2026-12-03; free up to $2,500 monthly tracked revenue, then 1%). Organizations may be billed directly (Apple allows apps sold directly to organizations to use other payment methods).

## At launch

Decided 2026-12-03 (planning round 2). The full model below ships at launch, including live AI, Sparks, and Spark packs. It replaces the earlier lean MVP plan (hearts and subscription only). Prices and plans are unchanged by the 2026-12-17 pivot; only exercise names and the daily puzzle name changed (Daily Bug is now Daily Catch).

- **Free:** every lesson, streaks, XP, Daily Catch, widget, 5 hearts (1 refills every 4 hours), 10 Sparks per day, a preview of each boss level.
- **Paid** (monthly, annual with 14-day trial, founding lifetime): unlimited hearts, 1,500 Sparks per month, 2 streak freezes per month, the Daily Catch archive, early access to new units (1 to 2 weeks before free users), full boss levels.
- **AI spend caps:** when the free daily cap is hit, free users get pre-generated fallbacks for live exercises (no Spark charged). Paid users keep live AI up to a separate paid cap. See `06-ai-system.md`.
- Paywall moments: end of onboarding (skippable), out of hearts, out of Sparks, boss levels.

## Plans

| Plan | Price | Notes |
|---|---|---|
| Free | $0 | Core lessons, 10 Sparks/day, hearts |
| Monthly | $4.99/month | All paid features |
| Annual | $29.99/year | 14-day free trial (introductory offer). Main plan shown on paywall. |
| Founding Lifetime | $49.99 once | First 500 buyers or launch window only. Non-consumable. |
| Lifetime (standard) | $89.99 once | After the founding offer ends |

Apple Small Business Program: 15% commission. Net per paying user is roughly $25/year whether they are annual or monthly (average monthly retention ~6 months).

## Free vs paid

| Feature | Free | Paid |
|---|---|---|
| All core lessons (static exercises) | Yes | Yes |
| Streaks, XP, Daily Catch, widget | Yes | Yes |
| Hearts | 5, refill 1 per 4 hours | Unlimited |
| Pool AI exercises (Spot the Hallucination; Spot the Bug and Code Review in AI for Coding) | Counted against daily Sparks | Included in monthly Sparks |
| Sparks | 10/day (don't accumulate past 10) | 1,500/month (roll over up to 1 month) |
| Prompt Duel, Teach It Back, Spot the Hallucination Explain | Uses Sparks | Uses Sparks |
| Boss levels | Preview of step 1 | Yes |
| Streak freezes | Earn 1 at 7 and 30 days | 2 per month |
| Daily Catch archive | No | Yes |
| New units | When released | 1 to 2 weeks early |
| Live AI when the free daily cap is hit | Pre-generated fallback, no Spark charged | Live AI continues (separate cap) |
| Adaptive weak-spot review | No | Yes |
| Explain My Project (later) | No | Yes |
| On-device hints | Yes | Yes |
| Spark packs | Can buy | Can buy |

Lifetime users get the same monthly Spark allowance as subscribers once Sparks exist (open question to confirm).

## Sparks

Sparks are the in-app currency for AI-powered exercises. Never call them tokens in the UI.

### Earning
- Daily free allowance (free: 10/day, paid: monthly grant)
- Streak milestones: 7 days (+20), 30 days (+50), 100 days (+150)
- Referral: inviter +100, invitee +50, when the invitee completes their first lesson
- Unit completion: +10

### Spending
- Pool AI exercise: 1 (free users), included (paid users, still decremented but from a large grant)
- Prompt Duel: 1
- Teach It Back: 1
- Spot the Hallucination Explain step: 1
- Build Challenge (Later, moved out of launch on 2026-12-17): 3 per attempt

### Packs (consumable IAP)
| Pack | Price | AI cost to us (est.) |
|---|---|---|
| 150 Sparks | $0.99 | < $0.05 |
| 500 Sparks | $2.99 | < $0.15 |
| 1,500 Sparks | $6.99 | < $0.45 |

Purchased Sparks never expire. Granted Sparks follow the rules above.

### Ledger
Append-only `spark_ledger` with reasons (`daily_grant`, `monthly_grant`, `purchase`, `referral`, `streak_bonus`, `spend_prompt_duel`, `refund`...). Balance = sum. Purchased Sparks are credited only by the backend when RevenueCat's webhook reports the purchase (idempotent by transaction id), never by the app.

How the caps work (issue #68, migration `20261217000100_spark_grants.sql`):
- **Allowance Sparks** are `daily_grant` and `monthly_grant`. Everything else positive (purchases, bonuses, referrals, refunds) is **kept** and never expires.
- Spending uses allowance Sparks first, so a learner never loses purchased or earned Sparks to a cap.
- Caps are applied by topping up, never by changing or expiring rows: a free claim tops allowance up to 10 once per local day; a paid claim adds up to 1,500 once per local calendar month and caps allowance at 3,000 (one month of rollover).
- Each grant period is recorded in `spark_allowance_claims`, so claiming twice in a period never tops up twice. Bonuses are once per event (unique on user, reason, ref id): streak milestones use `streak-7`, `streak-30`, `streak-100`; unit completion uses the unit id.
- Nobody can UPDATE or DELETE ledger rows, the service role included. The only delete is the cascade when the account itself is deleted.

## Store setup

Ids must match in App Store Connect, RevenueCat, and `ios/Config/Products.storekit`. The app keeps them in `StoreCatalog` (`ios/LearnApp/Services/StoreCatalog.swift`).

| Product id | Type | Price |
|---|---|---|
| `one.nullstack.learn.pro.monthly` | Auto-renewable, group "Pro" | $4.99/month |
| `one.nullstack.learn.pro.annual` | Auto-renewable, group "Pro", 14-day free trial | $29.99/year |
| `one.nullstack.learn.pro.lifetime.founding` | Non-consumable | $49.99 |
| `one.nullstack.learn.pro.lifetime` | Non-consumable | $89.99 |
| `one.nullstack.learn.sparks.150` | Consumable | $0.99 |
| `one.nullstack.learn.sparks.500` | Consumable | $2.99 |
| `one.nullstack.learn.sparks.1500` | Consumable | $6.99 |

- **RevenueCat:** one entitlement `pro`, attached to the four plan products (not the Spark packs). Offerings `founding` (annual, monthly, founding lifetime) and `standard` (annual, monthly, lifetime); make `founding` current until the founding offer ends. A RevenueCat Paywall on each offering.
- **App:** the public Apple SDK key goes in `REVENUECAT_API_KEY` (`ios/Config/Secrets.Release.xcconfig`, gitignored). Without it the app falls back to plain StoreKit.
- **Local testing:** in Xcode, Edit Scheme, Run, Options, StoreKit Configuration: `Products.storekit`. Leave `REVENUECAT_API_KEY` empty. Purchase, trial, restore, expiry, refunds, and Ask to Buy can then be tested from Debug, StoreKit, Manage Transactions.

## Trial

- 14-day free trial on the annual plan via an App Store introductory offer, configured in App Store Connect and shown through RevenueCat.
- Shown: at the end of onboarding (with a clear "Continue for free" option) and at moments of desire (out of Sparks, out of hearts, boss level).
- Trial users get the full paid experience.
- Local notification 2 days before the trial ends (respect notification permission). Reduces refunds and bad reviews.

## Paywall design rules

The paywall is a **RevenueCat Paywall** (built in the RevenueCat dashboard, styled with our colors and fonts), so copy, layout, and plan order can change without an app update and can be A/B tested with RevenueCat Experiments. These rules apply to whatever is configured there:
- Headline about outcome, not features: "Get better answers from AI. Know when to trust them."
- Annual plan preselected, showing per-month equivalent ($2.50/month).
- Clear trial terms and renewal price (App Store requirement).
- Restore purchases link. Terms and Privacy links.
- Founding lifetime shown as a separate card while the offer is live, with the remaining count (server-tracked, also shown on the website).
- Close button always visible.

## App Store rules to respect
- All digital goods via IAP (subscriptions, lifetime, Spark packs).
- Never reward ratings or reviews.
- Referral rewards are allowed (no requirement to rate or review).
- Clearly disclose subscription terms.
- Restore purchases must work.

## Additional revenue (later)
1. **Sponsored tracks:** a company pays to sponsor a free job track (clearly labeled "Sponsored"). Content still goes through the verification pipeline, and lessons stay tool-neutral outside the sponsored track. Requires a few thousand active users.
2. **School and team licenses** (not at launch): per-seat pricing ($3 to $5/student/month), teacher dashboard. Billed directly to the organization.
3. **Paid certificates:** small one-time fee for a verified completion certificate (via IAP).
4. **Win-back offers:** discounted annual for lapsed subscribers.
5. **Regional pricing:** lower prices in price-sensitive markets via App Store Connect.

Not doing: banner ads, affiliate links inside lessons.

## Revenue model (year 1 scenarios)

| Scenario | Downloads | Paid conversion | Paying users | Year 1 revenue |
|---|---|---|---|---|
| Conservative | 5,000 | 2% | 100 | ~$4k (incl. ~30 lifetime) |
| Realistic | 20,000 | 3% | 600 | ~$20k (incl. ~100 lifetime) |
| Strong | 80,000 | 4% | 3,200 | ~$100k+ |

Goal: $10k in year 1 ≈ 400 paying users ≈ 13,000 to 15,000 downloads.

## Price increases
Start cheap. Once there are reviews and steady traffic, test $39.99/year for new users only. Existing subscribers keep their price.
