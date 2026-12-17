import DesignSystem
import SwiftUI

@main
struct LearnApp: App {
    @State private var purchases: PurchaseService
    @State private var heartsStore = HeartsStore()
    @State private var onboardingStore = OnboardingStore()
    @State private var authService = AuthService.live()
    // Its API follows the account (see `.onChange(of: authService.userId)` below).
    @State private var sparksStore = SparksStore()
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
                .environment(authService)
                .environment(sparksStore)
                .tint(LearnColor.accent)
                // Every install starts as a guest (anonymous session), retried when offline.
                .task { await authService.start() }
                // Paid learners have unlimited hearts (docs/08-monetization.md).
                .onChange(of: purchases.isPaid, initial: true) { _, isPaid in
                    heartsStore.hasUnlimitedHearts = isPaid
                    // A new plan brings the monthly Spark grant.
                    Task { await sparksStore.refresh() }
                }
                // RevenueCat follows the account: guest, signed in, or signed out.
                // So do Sparks: the store calls the API with this account's token.
                .onChange(of: authService.userId, initial: true) { oldUserId, userId in
                    Task { await purchases.identify(userId: userId) }
                    if oldUserId != userId { sparksStore.reset() }
                    sparksStore.api = userId == nil ? nil : authService.sparksAPI()
                    Task { await sparksStore.refresh() }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            // Stores refilled hearts and keeps a clock-moved-back timer restart.
            heartsStore.refresh()
            Task { await authService.start() }
            // A subscription can expire or renew while the app is in the background.
            Task { await purchases.refresh() }
            // Claims today's free Sparks (or the monthly grant) and syncs the balance.
            Task { await sparksStore.refresh() }
        }
    }
}
