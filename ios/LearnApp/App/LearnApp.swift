import DesignSystem
import SwiftUI

@main
struct LearnApp: App {
    @State private var heartsStore = HeartsStore()
    @State private var setupStore = SetupStore()
    @State private var unitProgressStore = UnitProgressStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(heartsStore)
                .environment(setupStore)
                .environment(unitProgressStore)
                .tint(LearnColor.accent)
        }
        .onChange(of: scenePhase) { _, phase in
            // Stores refilled hearts and keeps a clock-moved-back timer restart.
            if phase == .active { heartsStore.refresh() }
        }
    }
}
