import DesignSystem
import Models
import SwiftUI

/// Profile learning settings (docs/19-screens.md, S39): the lesson plan, and the daily goal picked
/// in onboarding.
/// `LearnApp` passes a change to `ProgressStore`, and `ProfileSync` sends it to the account.
struct LearningSection: View {
    @Environment(OnboardingStore.self) private var onboarding: OnboardingStore?
    @Environment(PlanStore.self) private var planStore: PlanStore?
    @Binding var showsPlan: Bool

    var body: some View {
        if let onboarding {
            @Bindable var onboarding = onboarding
            Section {
                if let planStore {
                    Button { showsPlan = true } label: {
                        VStack(alignment: .leading, spacing: Spacing.xxs) {
                            Text("Lesson plan")
                                .font(LearnFont.body)
                                .foregroundStyle(LearnColor.textPrimary)
                            Group {
                                if planStore.plan == nil {
                                    Text("Answer four questions to get your own plan.")
                                } else {
                                    Text("See your plan or change it.")
                                }
                            }
                            .font(LearnFont.footnote)
                            .foregroundStyle(LearnColor.textSecondary)
                        }
                    }
                }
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

#Preview("Light") { List { LearningSection(showsPlan: .constant(false)) }.environment(OnboardingStore()).environment(PlanStore()) }

#Preview("Dark") { List { LearningSection(showsPlan: .constant(false)) }.environment(OnboardingStore()).environment(PlanStore()).preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") {
    List { LearningSection(showsPlan: .constant(false)) }.environment(OnboardingStore()).environment(PlanStore()).dynamicTypeSize(.accessibility5)
}
