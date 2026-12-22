# App Store submission

What to enter in App Store Connect so the app passes App Review the first time: App Privacy labels, the age rating questionnaire, and review notes. Written 2026-12-17 (issue #92) against Apple's App Store Connect help pages as of December 2026. Recheck the questions in App Store Connect before submitting: Apple changes them. Brand words below are written as `{appName}`, `{Sparks}`, and `{dailyName}` (see `02-brand.md`).

The privacy labels must match the privacy policy (`web/src/pages/privacy.html`) and the collection rules in `17-operations.md`. If one changes, change all three.

## App Privacy labels

### Definitions that decide the answers

- **Collected** means sent off the device and kept longer than it takes to answer the request. Data processed only on the device, or sent and thrown away right after the request, is not collected.
- **Linked to the user** means tied to an account id, name, or email. Apple decides this per data type, not per purpose: if any use of a data type is tied to the account, the whole type is linked.
- **Tracking** means combining our data with other companies' data for ads, or sharing it with a data broker. We do neither.
- Data Apple collects (Sign in with Apple, payments, Xcode Organizer crash reports) is Apple's to disclose, not ours.

### Answers

Tracking: **No.** The app never shows the App Tracking Transparency prompt.

| Category > data type | Collected? | What it is | Purposes | Linked? | Tracking? |
|---|---|---|---|---|---|
| Contact Info > Email Address | Yes | Email shared through Sign in with Apple (often a private relay address) | App Functionality | Yes | No |
| Identifiers > User ID | Yes | Supabase user id, also the RevenueCat customer id | App Functionality | Yes | No |
| Identifiers > Device ID | Yes | Random install UUID used as the PostHog distinct id | Analytics | No | No |
| Purchases > Purchase History | Yes | Plans and {Sparks} packs bought, subscription status (RevenueCat, `spark_ledger`) | App Functionality | Yes | No |
| User Content > Other User Content | Yes | Text typed in live AI exercises: sent to the AI provider, and a short excerpt kept in `ai_calls` when a call fails | App Functionality | Yes | No |
| Usage Data > Product Interaction | Yes | Progress, answers right or wrong, XP, streak, {dailyName} results (server, by user id); anonymous events in PostHog | App Functionality, Analytics | Yes | No |
| Diagnostics > Performance Data | Yes | AI call latency and success per user in `ai_calls`; `ai_request` latency in PostHog | App Functionality, Analytics | Yes | No |

Not collected (answer No): Health and Fitness, Financial Info (Apple handles payment details), Location, Sensitive Info, Contacts, Photos or Videos, Audio, Gameplay Content, Customer Support (see below), Other User Content beyond the row above, Browsing History, Search History, Crash Data (only through Apple), Other Diagnostic Data, Name, Phone Number, Physical Address, Other Contact Info, Credit Info, Other Financial Info, Advertising Data, Other Usage Data, Other Data.

Notes:

- **Usage Data is linked.** `17-operations.md` said "Usage Data, not linked". PostHog events are anonymous, but the same data type (Product Interaction) is also stored on the server with the user id to save progress, so Apple's form requires Linked. The anonymous install id is the one not-linked item.
- **Customer Support emails** are optional, infrequent, and sent by the user, which meets Apple's criteria for optional disclosure. Not declared.
- **Waitlist emails** are collected by the website, not the app. Not part of the app label.
- **MetricKit:** if the app ever uploads MetricKit payloads to our backend, add Diagnostics > Crash Data and Performance Data for App Functionality. Today crash reports come only through Xcode Organizer.
- **Adding an SDK** (any third-party code) means rechecking this table before the next submission.

## Age rating

Target rating: **13+**, the age the terms require (`17-operations.md`, Privacy and legal). The questionnaire answers below calculate a lower rating, so use **Override to Higher Age Rating** and pick 13+. Apple allows this when the app's terms set a higher minimum age.

| Section | Question | Answer | Why |
|---|---|---|---|
| In-App Controls | Parental Controls | No | None in the app |
| In-App Controls | Age Assurance | No | Age is stated in the terms, not checked in the app |
| Capabilities | Unrestricted Web Access | No | No browser. `WKWebView` only renders learner-built pages in Build Challenges, which moved to Later |
| Capabilities | User-Generated Content | No | Text a learner types goes only to the AI and back to that learner. Nothing is shown to other users |
| Capabilities | Social Media | No | No feed. Leagues and friends are V1.1: revisit then |
| Capabilities | Messaging and Chat | No | No user-to-user communication |
| Capabilities | Shared Location | No | |
| Capabilities | Advertising | No | |
| Mature Themes | Profanity or Crude Humor | None | Content rules in `02-brand.md` |
| Mature Themes | Horror/Fear Themes | None | |
| Mature Themes | Alcohol, Tobacco, or Drug Use or References | None | |
| Mature Themes | Dating and Relationships | No | The AI is not a companion |
| Medical or Wellness | Medical or Treatment Information | None | Unit 7 teaches not to trust AI on medical questions; it gives no medical guidance itself. If a lesson's example quotes medical advice, answer Infrequent |
| Medical or Wellness | Health or Wellness Topics | None | |
| Sexuality or Nudity | Mature or Suggestive Themes | None | Recheck after content for units 7, 10, and 11 is written |
| Sexuality or Nudity | Sexual Content or Nudity | None | |
| Sexuality or Nudity | Graphic Sexual Content and Nudity | None | |
| Violence | Cartoon or Fantasy Violence | None | |
| Violence | Realistic Violence | None | |
| Violence | Prolonged Graphic or Sadistic Realistic Violence | None | |
| Violence | Guns or Other Weapons | None | |
| Chance-Based Activities | Gambling | No | {Sparks} can't be exchanged for money |
| Chance-Based Activities | Simulated Gambling | None | |
| Chance-Based Activities | Contests | Infrequent | {dailyName} has a daily time score. Answer Frequent once leagues ship |
| Chance-Based Activities | Loot Boxes | No | Nothing random is sold |

Age Suitability URL: leave empty (optional).

**Live AI and moderation.** If App Store Connect asks about AI-generated content, answer that live AI output is shown only to the learner who asked, inside a fixed exercise, through structured output with input length caps, and that the backend refuses requests for harmful content (`06-ai-system.md`). The same text goes in the review notes.

## App Review notes

Paste into App Review Information > Notes. Replace `[site]` with the live domain and the brand placeholders with the real words before submitting. Reaching unit 3 takes a reviewer several lessons or checkpoints: see open question 32.

```
{appName} teaches software engineering with AI, in short daily lessons: directing coding agents, context, web architecture, and system design.

No login is needed. Tap "Start" on the welcome screen to use the app as a guest. Sign in with Apple is optional and only saves progress across devices.

Live AI exercises: the "Teach It Back" exercise sends the learner's short explanation to an AI model through our own backend (no API keys in the app). Output is shown only to that learner, uses structured output with length caps, and the backend refuses requests for harmful content. Answers are compared with a fixed, stored rubric. The first one is in Unit 3 ("Context: what the AI can see"), lesson 2. Earlier units can be skipped by passing their checkpoint (80%).

Boss levels: each unit ends with one. Free users see a preview; the full level needs a subscription. The first one follows Unit 1's lessons, at the end of the Unit 1 path.

In-app purchases (sandbox): Settings > Restore purchases, and the paywall from Settings or after onboarding. Plans: monthly, annual with a 14-day free trial, founding lifetime, standard lifetime, and three {Sparks} packs (consumable credits for live AI exercises). All purchases use StoreKit through RevenueCat. Sign in with a sandbox Apple ID to test.

Account deletion: Settings > Account > Delete account (signed in) or Reset progress (guest).

Privacy policy: [site]/privacy/  Terms: [site]/terms/  Support: [site]/support/
```

Contact information: the owner's name, phone, and email (App Store Connect only, never in the repo).

Demo account: not needed, because guest mode reaches every feature without sign-in.

## Before submitting

- [ ] Privacy policy URL and support URL set in App Store Connect (`web/` built with `pnpm build:release`).
- [ ] `WEBSITE_BASE_URL` set in `ios/Config/Base.xcconfig`, so Profile and the StoreKit paywall show our Privacy policy, Terms and Support links (without it, Terms falls back to Apple's standard EULA, and Privacy policy and Support are hidden, which App Review rejects). The RevenueCat Paywall has Terms and Privacy links set in the dashboard.
- [ ] Privacy labels entered as above, then checked against the published privacy policy.
- [ ] Age rating questionnaire answered, overridden to 13+.
- [ ] Review notes pasted with the brackets filled in.
- [ ] Every product has a review screenshot and description, and the subscription group has a localized name.
- [ ] The annual plan's introductory offer is set (14-day free trial) and the paywall terms line matches it.
