import DesignSystem
import Models
import SwiftUI

/// The three top-level tabs (docs/10-ios-app.md, Navigation).
enum AppTab: Hashable {
    case learn, daily, profile
}

struct RootView: View {
    @State private var selection: AppTab = .learn
    @Environment(SetupStore.self) private var setupStore

    var body: some View {
        TabView(selection: $selection) {
            Tab("Learn", systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill", value: .learn) {
                HomeView()
            }
            Tab("Daily", systemImage: "ladybug.fill", value: .daily) {
                DailyBugView()
            }
            Tab("Profile", systemImage: "person.crop.circle.fill", value: .profile) {
                ProfileView()
            }
        }
        // The setup questions (S3) until they are saved. The rest of onboarding (S1, S2, S4 to S7)
        // wraps this step in issue #37.
        .fullScreenCover(isPresented: needsSetup) {
            NavigationStack {
                OnboardingQuestionsView(mode: .onboarding, dailyGoalLessons: setupStore.dailyGoalLessons) {}
            }
            .interactiveDismissDisabled()
        }
    }

    private var needsSetup: Binding<Bool> {
        Binding(get: { !setupStore.hasCompletedSetup }, set: { _ in })
    }
}

private let previewAnswers = SetupAnswers(shippedLevel: .prototype, gitLevel: .aiDoesIt, aiTools: [.chat], buildGoal: .website)

#Preview("Light") {
    RootView().tint(LearnColor.accent).environment(SetupStore.preview(answers: previewAnswers))
}

#Preview("Dark") {
    RootView().tint(LearnColor.accent).environment(SetupStore.preview(answers: previewAnswers)).preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    RootView().tint(LearnColor.accent).environment(SetupStore.preview(answers: previewAnswers)).dynamicTypeSize(.accessibility5)
}

#Preview("Setup questions") {
    RootView().tint(LearnColor.accent).environment(SetupStore.preview())
}
