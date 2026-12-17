import DesignSystem
import SwiftUI

@main
struct LearnApp: App {
    @State private var heartsStore = HeartsStore()
    @State private var progressStore = ProgressStore.live()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(heartsStore)
                .environment(progressStore)
                .tint(LearnColor.accent)
        }
        .onChange(of: scenePhase) { _, phase in
            // Stores refilled hearts and keeps a clock-moved-back timer restart. Settles the
            // streak for days missed while the app was away and recounts today's goal.
            if phase == .active {
                heartsStore.refresh()
                progressStore?.refresh()
            }
        }
    }
}
