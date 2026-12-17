import DesignSystem
import SwiftUI

@main
struct LearnApp: App {
    @State private var purchases: PurchaseService
    @State private var heartsStore = HeartsStore()
    @State private var progressStore = ProgressStore.live()
    @State private var onboardingStore = OnboardingStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let purchases = PurchaseService()
        purchases.start(config: AppConfig.load())
        _purchases = State(initialValue: purchases)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(heartsStore)
                .environment(purchases)
                .environment(onboardingStore)
                .environment(progressStore)
                .tint(LearnColor.accent)
                // Paid learners have unlimited hearts (docs/08-monetization.md).
                .onChange(of: purchases.isPaid, initial: true) { _, isPaid in
                    heartsStore.hasUnlimitedHearts = isPaid
                    // Paid learners get 2 streak freezes a month instead of milestone freezes.
                    progressStore?.setPaid(isPaid)
                }
                // The goal picked in onboarding (S3) drives the daily goal strip and the streak.
                .onChange(of: onboardingStore.answers.dailyGoal, initial: true) { _, goal in
                    progressStore?.setDailyGoal(lessonsPerDay: goal.lessons)
                }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            // Stores refilled hearts and keeps a clock-moved-back timer restart.
            heartsStore.refresh()
            // Settles the streak for days missed while the app was away and recounts today's goal.
            progressStore?.refresh()
            // A subscription can expire or renew while the app is in the background.
            Task { await purchases.refresh() }
        }
    }
}
