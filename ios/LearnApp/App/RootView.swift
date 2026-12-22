import DesignSystem
import Models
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
            if let exercise = Self.uiTestExercise {
                LessonRunnerView(session: LessonSession(lesson: HandsOnPreviewData.lesson(with: exercise), exercises: [exercise], hearts: 5))
            } else if let screen = Self.uiTestScreen {
                screen
            } else if onboarding.hasOnboarded {
                MainTabsView()
            } else {
                OnboardingFlowView()
            }
        }
        .animation(reduceMotion ? nil : .easeInOut, value: onboarding.hasOnboarded)
    }

    /// `-UITestExercise <name>` opens a lesson with one hands-on exercise, so UI tests reach it
    /// and its result banner without playing a lesson. Debug builds only.
    private static var uiTestExercise: Exercise? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "UITestExercise").flatMap(HandsOnPreviewData.exercise(named:))
        #else
        nil
        #endif
    }

    /// `-UITestScreen <name>` opens one screen with preview data, so UI tests can photograph
    /// screens that take a while to reach. Debug builds only.
    private static var uiTestScreen: AnyView? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "UITestScreen").flatMap(UITestScreens.screen(named:))
        #else
        nil
        #endif
    }
}

/// The three tabs. Learn is selected after onboarding (S7).
struct MainTabsView: View {
    @State private var selection: AppTab = .learn
    @Environment(DailyCatchStore.self) private var dailyCatch: DailyCatchStore?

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
        // Widgets and notifications open `learn://` links.
        .onOpenURL { url in
            guard let link = DeepLink(url: url) else { return }
            open(link)
        }
    }

    private func open(_ link: DeepLink) {
        switch link {
        case .path: selection = .learn
        case .daily: selection = .daily
        case .dailyPlay:
            selection = .daily
            dailyCatch?.requestPlay()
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
