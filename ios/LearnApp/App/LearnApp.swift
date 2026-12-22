import DesignSystem
import Models
import SwiftUI
import UserNotifications

@main
struct LearnApp: App {
    @State private var purchases: PurchaseService
    @State private var heartsStore = HeartsStore(now: DebugClock.now)
    @State private var progressStore = ProgressStore.live(now: DebugClock.now)
    @State private var onboardingStore: OnboardingStore
    /// The learner's own plan, which sets the order of the path.
    @State private var planStore = Self.makePlanStore()
    @State private var authService = Self.makeAuthService()
    // Its API follows the account (see `.onChange(of: authService.userId)` below).
    @State private var sparksStore = SparksStore()
    // Its API follows the account too.
    @State private var liveAI = LiveAIService(monitorsNetwork: true)
    // Uploads finished lessons to `/progress/sync`; its API follows the account too.
    @State private var progressSync = Self.makeProgressSync()
    // Sends onboarding answers to the account with PATCH /me (#211); follows the account too.
    @State private var profileSync = ProfileSync()
    @State private var foundingStore = FoundingStore()
    /// Off until a PostHog key is set (docs/17-operations.md).
    @State private var analytics = Analytics.live(config: AppConfig.load())
    @AppStorage(Analytics.enabledKey) private var shareAnalytics = Analytics.enabledByDefault
    // Today's Daily Catch and results played offline; its API follows the account too.
    @State private var dailyCatchStore = DailyCatchStore.live(now: DebugClock.now)
    /// Offline notes on Learn and Profile (lessons themselves never need a connection).
    @State private var network = NetworkMonitor.live()
    @State private var notifications = Notifications(now: DebugClock.now)
    @Environment(\.scenePhase) private var scenePhase

    init() {
        _onboardingStore = State(initialValue: Self.makeOnboardingStore())
        _purchases = State(initialValue: Self.makePurchases())
        // Tapping a reminder opens its `learn://` link.
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(heartsStore)
                .environment(purchases)
                .environment(onboardingStore)
                .environment(planStore)
                .environment(authService)
                .environment(sparksStore)
                .environment(liveAI)
                .environment(progressStore)
                .environment(foundingStore)
                .environment(progressSync)
                .environment(\.analytics, analytics)
                .environment(dailyCatchStore)
                .environment(network)
                .environment(notifications)
                .tint(LearnColor.accent)
                // Every install starts as a guest (anonymous session), retried when offline.
                .task { await authService.start() }
                .task { trackAppOpen() }
                .onChange(of: shareAnalytics) { _, enabled in analytics.optOutChanged(enabled: enabled) }
                // Founding spots for the paywall's offering choice and count line (public call).
                .task {
                    foundingStore.api = authService.foundingAPI()
                    await foundingStore.refresh()
                }
                // Downloads content packs published since this build; they show on next launch (#38).
                .task {
                    guard let config = AppConfig.load(), let updater = ContentUpdater.live(config: config) else { return }
                    await updater.update()
                }
                // Paid learners have unlimited hearts (docs/08-monetization.md).
                .onChange(of: purchases.isPaid, initial: true) { _, isPaid in
                    heartsStore.hasUnlimitedHearts = isPaid
                    // A new plan brings the monthly Spark grant.
                    Task { await sparksStore.refresh() }
                    // Paid learners get 2 streak freezes a month instead of milestone freezes.
                    progressStore?.setPaid(isPaid)
                }
                // The goal picked in onboarding (S3) drives the daily goal strip and the streak.
                .onChange(of: onboardingStore.answers.dailyGoal, initial: true) { _, goal in
                    progressStore?.setDailyGoal(lessonsPerDay: goal.lessons)
                }
                .onChange(of: onboardingStore.answers) { syncProfile() }
                .onChange(of: onboardingStore.hasOnboarded) { _, hasOnboarded in
                    // Onboarding starts again (sign out, reset): the old plan goes with the answers.
                    if !hasOnboarded { planStore.reset() }
                    syncProfile()
                }
                .onChange(of: planStore.plan) { syncProfile() }
                // RevenueCat follows the account: guest, signed in, or signed out.
                // So do Sparks: the store calls the API with this account's token.
                .onChange(of: authService.userId, initial: true) { oldUserId, userId in
                    Task { await purchases.identify(userId: userId) }
                    if oldUserId != userId { sparksStore.reset() }
                    sparksStore.api = userId == nil ? nil : authService.sparksAPI()
                    liveAI.api = userId == nil ? nil : authService.liveAIAPI()
                    Task { await sparksStore.refresh() }
                    // Queued progress follows the learner on this device to the new account;
                    // only the totals mirrored from the old one are cleared.
                    if oldUserId != userId { progressSync.clearTotals() }
                    progressSync.api = userId == nil ? nil : authService.progressAPI()
                    progressSync.onSparkBalance = { [sparksStore] balance in sparksStore.update(remaining: balance) }
                    Task { await progressSync.flush() }
                    if oldUserId != userId { profileSync.reset() }
                    profileSync.api = userId == nil ? nil : authService.profileAPI()
                    syncProfile()
                    planStore.api = userId == nil ? nil : authService.planAPI()
                    dailyCatchStore.api = userId == nil ? nil : authService.dailyCatchAPI()
                    Task { await dailyCatchStore.refresh() }
                }
                // Reminders follow the goal, the Daily Catch, the trial, and the settings.
                .onChange(of: progressStore?.lessonsToday, initial: true) { rescheduleReminders() }
                .onChange(of: dailyCatchStore.todayResult) { rescheduleReminders() }
                .onChange(of: purchases.entitlement) { rescheduleReminders() }
                .onChange(of: notifications.settings) { rescheduleReminders() }
        }
        .onChange(of: scenePhase) { _, phase in
            // Queued analytics go out when the app leaves the screen.
            if phase == .background { Task { await analytics.flush() } }
            guard phase == .active else { return }
            // Stores refilled hearts and keeps a clock-moved-back timer restart.
            heartsStore.refresh()
            // Settles the streak for days missed while the app was away and recounts today's goal.
            progressStore?.refresh()
            Task { await authService.start() }
            // A subscription can expire or renew while the app is in the background.
            Task { await purchases.refresh() }
            // Claims today's free Sparks (or the monthly grant) and syncs the balance.
            Task { await sparksStore.refresh() }
            // Back online or back in the app: upload anything queued offline.
            Task { await progressSync.flush() }
            // Retries a profile update that failed offline, and picks up a time zone change.
            syncProfile()
            // Today's puzzle (a new day may have started) and results played offline.
            Task { await dailyCatchStore.refresh() }
            rescheduleReminders()
        }
    }

    private func syncProfile() {
        let answers = onboardingStore.answers
        let hasOnboarded = onboardingStore.hasOnboarded
        let plan = planStore.plan
        Task {
            await profileSync.sync(answers: answers, hasOnboarded: hasOnboarded)
            await profileSync.sync(plan: plan, hasOnboarded: hasOnboarded)
        }
    }

    /// `app_open`, with `is_first_open` true only on the first launch of this install.
    private func trackAppOpen() {
        let key = "analytics.hasOpened"
        let isFirst = !UserDefaults.standard.bool(forKey: key)
        UserDefaults.standard.set(true, forKey: key)
        analytics.track(.appOpen(isFirstOpen: isFirst))
    }

    /// UI tests (LearnAppUITests) start from a known state: `-UITestResetOnboarding` shows
    /// onboarding, `-UITestSkipOnboarding` opens the tabs, `-UITestFinishOnboarding` opens
    /// them as if onboarding just ended. Debug builds only.
    private static func makeOnboardingStore() -> OnboardingStore {
        let store = OnboardingStore()
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-UITestResetOnboarding") { store.reset() }
        if arguments.contains("-UITestSkipOnboarding") { store.complete() }
        if arguments.contains("-UITestFinishOnboarding") { store.complete(opensFirstLesson: true) }
        #endif
        return store
    }

    /// `-UITestPlan` starts with a plan of one unit whose first lesson is optional, so "More to
    /// learn" is close to the top. Nothing is stored. Debug builds only.
    private static func makePlanStore() -> PlanStore {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-UITestPlan"),
           let defaults = UserDefaults(suiteName: "ui-test.plan"),
           let unit = AppContent.library.units.values.min(by: Models.Unit.comesBefore) {
            let store = PlanStore(defaults: defaults)
            store.save(LearningPlan(
                answers: PlanAnswers(experience: .somethingSmall, aiUse: .chat, goal: .buildApp),
                units: [.init(unitId: unit.id, optionalLessonIds: Array(unit.lessonIds.prefix(1)))]
            ))
            return store
        }
        #endif
        return PlanStore()
    }

    /// `-UITestGuest` and `-UITestSignedIn` show the account rows in builds without an API key
    /// (CI). Nothing is stored in the Keychain and no server answers. Debug builds only.
    private static func makeAuthService() -> AuthService {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        let signedIn = arguments.contains("-UITestSignedIn")
        if signedIn || arguments.contains("-UITestGuest"), let url = URL(string: "http://127.0.0.1:9/auth/v1") {
            let session = AuthSession(
                accessToken: "ui-test", refreshToken: "ui-test", expiresAt: .distantFuture,
                userId: "ui-test", isAnonymous: !signedIn
            )
            return AuthService(
                client: AuthClient(authURL: url, anonKey: "ui-test", transport: URLSessionTransport()),
                api: nil,
                store: InMemorySessionStore(session)
            )
        }
        #endif
        return .live()
    }

    /// `-UITestSubscriber` and `-UITestLifetime` pretend that plan is active, because CI has no
    /// store account. Debug builds only.
    private static func makePurchases() -> PurchaseService {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-UITestSubscriber") {
            return PurchaseService(entitlement: Entitlement(
                plan: .subscription, expiresAt: .now.addingTimeInterval(12 * 24 * 60 * 60)
            ))
        }
        if arguments.contains("-UITestLifetime") {
            return PurchaseService(entitlement: Entitlement(plan: .lifetime))
        }
        #endif
        let purchases = PurchaseService()
        purchases.start(config: AppConfig.load())
        return purchases
    }

    /// `-UITestUnsynced` starts with one lesson that never uploads. Debug builds only.
    private static func makeProgressSync() -> ProgressSyncQueue {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-UITestUnsynced"),
           let defaults = UserDefaults(suiteName: "ui-test.unsynced") {
            let queue = ProgressSyncQueue(defaults: defaults)
            queue.reset()
            queue.record([ProgressEvent(kind: .lessonComplete(lessonId: "ui-test", xp: 10, accuracy: 1, isReplay: false))])
            return queue
        }
        #endif
        return ProgressSyncQueue()
    }

    /// Replaces pending reminders from the learner's state now (docs/19-screens.md, Notifications).
    private func rescheduleReminders() {
        let entitlement = purchases.entitlement
        let state = ReminderState(
            streak: progressStore?.streakDays ?? 0,
            freezes: progressStore?.streak.freezes ?? 0,
            goalMetToday: progressStore?.goalProgress.isMet ?? false,
            dailyCatchPlayedToday: dailyCatchStore.todayResult != nil,
            recentPracticeMinutes: progressStore?.recentPracticeMinutes ?? [],
            trialEndsAt: entitlement.trialConvertsAt
        )
        Task { await notifications.reschedule(state: state) }
    }
}
