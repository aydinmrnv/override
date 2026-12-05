import DesignSystem
import Models
import SwiftUI

/// The option cards of one setup page (docs/19-screens.md, S3). Single-choice cards are buttons with
/// the selected trait; the AI tools cards are toggles ("selected" / "not selected").
struct SetupQuestionOptions: View {
    let page: SetupQuestionPage
    @Bindable var model: SetupQuestionsModel

    var body: some View {
        VStack(spacing: Spacing.xs) {
            switch page {
            case .shipped:
                ForEach(ShippedLevel.allCases, id: \.self) { level in
                    single(level.title, isSelected: model.shippedLevel == level) { model.shippedLevel = level }
                }
            case .git:
                ForEach(GitLevel.allCases, id: \.self) { level in
                    single(level.title, isSelected: model.gitLevel == level) { model.gitLevel = level }
                }
            case .aiTools:
                ForEach(AITool.allCases, id: \.self) { tool in
                    OptionCard(
                        tool.title,
                        status: model.isSelected(tool) ? .selected : .idle,
                        selection: .multiple,
                        accessibilityLabel: Text(verbatim: tool.accessibilityTitle)
                    ) {
                        toggle(tool)
                    }
                }
            case .buildGoal:
                ForEach(BuildGoal.allCases, id: \.self) { goal in
                    single(goal.title, isSelected: model.buildGoal == goal) { model.buildGoal = goal }
                }
            case .dailyGoal:
                ForEach(SetupStore.dailyGoalOptions, id: \.self) { lessons in
                    single(DailyGoalCopy.title(lessons: lessons), isSelected: model.dailyGoalLessons == lessons) {
                        model.dailyGoalLessons = lessons
                    }
                }
            }
        }
    }

    private func single(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        OptionCard(title, status: isSelected ? .selected : .idle, action: action)
    }

    private func toggle(_ tool: AITool) {
        if model.toggle(tool) {
            AccessibilityNotification.Announcement(
                String(localized: "Other choices cleared.", comment: "VoiceOver announcement when None yet clears the other AI tools.")
            ).post()
        }
    }
}

#Preview("Light") {
    SetupQuestionOptions(page: .shipped, model: SetupQuestionsModel(mode: .onboarding))
        .padding(Spacing.screen)
        .background(LearnColor.background)
}

#Preview("Dark") {
    SetupQuestionOptions(page: .aiTools, model: SetupQuestionsModel(mode: .onboarding))
        .padding(Spacing.screen)
        .background(LearnColor.background)
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    SetupQuestionOptions(page: .buildGoal, model: SetupQuestionsModel(mode: .onboarding))
        .padding(Spacing.screen)
        .background(LearnColor.background)
        .dynamicTypeSize(.accessibility5)
}
