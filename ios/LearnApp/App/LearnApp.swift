import DesignSystem
import SwiftUI

@main
struct LearnApp: App {
    @State private var purchases: PurchaseService
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let purchases = PurchaseService()
        purchases.start(config: AppConfig.load())
        _purchases = State(initialValue: purchases)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .tint(LearnColor.accent)
                .environment(purchases)
        }
        .onChange(of: scenePhase) { _, phase in
            // A subscription can expire or renew while the app is in the background.
            if phase == .active {
                Task { await purchases.refresh() }
            }
        }
    }
}
