import DesignSystem
import Models
import SwiftUI

/// Profile learning settings (docs/19-screens.md, S39): the daily goal picked in onboarding.
/// `LearnApp` passes a change to `ProgressStore`, and `ProfileSync` sends it to the account.
struct LearningSection: View {
    @Environment(OnboardingStore.self) private var onboarding: OnboardingStore?

    var body: some View {
        if let onboarding {
            @Bindable var onboarding = onboarding
            Section {
                Picker(selection: $onboarding.answers.dailyGoal) {
                    ForEach(DailyGoal.allCases, id: \.self) { goal in
                        Text("\(goal.lessons) lessons").tag(goal)
                    }
                } label: {
                    Text("Daily goal")
                        .foregroundStyle(LearnColor.textPrimary)
                }
                .haptic(.selection, trigger: onboarding.answers.dailyGoal)
            } header: {
                Text("Learning")
            }
            .listRowBackground(LearnColor.surface)
        }
    }
}

#Preview("Light") { List { LearningSection() }.environment(OnboardingStore()) }

#Preview("Dark") { List { LearningSection() }.environment(OnboardingStore()).preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") {
    List { LearningSection() }.environment(OnboardingStore()).dynamicTypeSize(.accessibility5)
}
