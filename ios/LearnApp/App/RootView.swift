import DesignSystem
import SwiftUI

/// The three top-level tabs (docs/10-ios-app.md, Navigation).
enum AppTab: Hashable {
    case learn, daily, profile
}

/// Onboarding until it is done, then the tabs (docs/19-screens.md, navigation map).
struct RootView: View {
    @Environment(OnboardingStore.self) private var onboarding
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if onboarding.hasOnboarded {
                MainTabsView()
            } else {
                OnboardingFlowView()
            }
        }
        .animation(reduceMotion ? nil : .easeInOut, value: onboarding.hasOnboarded)
    }
}

/// The three tabs. Learn is selected after onboarding (S7).
struct MainTabsView: View {
    @State private var selection: AppTab = .learn

    var body: some View {
        TabView(selection: $selection) {
            Tab("Learn", systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill", value: .learn) {
                HomeView()
            }
            Tab("Daily", systemImage: "sparkle.magnifyingglass", value: .daily) {
                DailyBugView()
            }
            Tab("Profile", systemImage: "person.crop.circle.fill", value: .profile) {
                ProfileView()
            }
        }
    }
}

#Preview("Light") {
    MainTabsView().tint(LearnColor.accent).environment(PurchaseService())
}

#Preview("Dark") {
    MainTabsView().tint(LearnColor.accent).environment(PurchaseService()).preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    MainTabsView().tint(LearnColor.accent).environment(PurchaseService()).dynamicTypeSize(.accessibility5)
}
