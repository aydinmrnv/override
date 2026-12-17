import DesignSystem
import SwiftUI

@main
struct LearnApp: App {
    @State private var purchases: PurchaseService
    @State private var heartsStore = HeartsStore()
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
                .tint(LearnColor.accent)
                // Paid learners have unlimited hearts (docs/08-monetization.md).
                .onChange(of: purchases.isPaid, initial: true) { _, isPaid in
                    heartsStore.hasUnlimitedHearts = isPaid
                }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            // Stores refilled hearts and keeps a clock-moved-back timer restart.
            heartsStore.refresh()
            // A subscription can expire or renew while the app is in the background.
            Task { await purchases.refresh() }
        }
    }
}
