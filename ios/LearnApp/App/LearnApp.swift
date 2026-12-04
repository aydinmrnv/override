import DesignSystem
import SwiftUI

@main
struct LearnApp: App {
    @State private var heartsStore = HeartsStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(heartsStore)
                .tint(LearnColor.accent)
        }
    }
}
