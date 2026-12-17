import DesignSystem
import SwiftUI

@main
struct LearnApp: App {
    @State private var heartsStore = HeartsStore()
    @State private var onboardingStore = OnboardingStore()
    @State private var authService = AuthService.live()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(heartsStore)
                .environment(onboardingStore)
                .environment(authService)
                .tint(LearnColor.accent)
                // Every install starts as a guest (anonymous session), retried when offline.
                .task { await authService.start() }
        }
        .onChange(of: scenePhase) { _, phase in
            // Stores refilled hearts and keeps a clock-moved-back timer restart.
            if phase == .active {
                heartsStore.refresh()
                Task { await authService.start() }
            }
        }
    }
}
