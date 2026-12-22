import DesignSystem
import Models
import SwiftUI

/// One page of S3 quick questions: a question, 3 to 5 cards, and Continue (disabled until a
/// choice). Tapping a card selects it; there is no auto-advance, to avoid accidental taps.
struct OnboardingQuestionView<Value: Hashable>: View {
    struct Option: Identifiable {
        let value: Value
        let label: String
        var id: Value { value }
    }

    let question: LocalizedStringKey
    let options: [Option]
    @Binding var selection: Value?
    let progress: Double?
    let onContinue: () -> Void

    var body: some View {
        OnboardingScaffold(progress: progress) {
            Text(question)
                .font(LearnFont.prompt)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: Spacing.xs) {
                ForEach(options) { option in
                    OptionCard(option.label, status: selection == option.value ? .selected : .idle) {
                        selection = option.value
                    }
                }
            }
            .haptic(.selection, trigger: selection)
        } footer: {
            PrimaryButton("Continue", action: onContinue)
                .disabled(selection == nil)
        }
    }
}

/// The daily goal question's answer labels. The plan questions are in `PlanQuestions.swift`.
enum OnboardingQuestions {
    typealias DailyGoalOption = OnboardingQuestionView<DailyGoal>.Option

    static let dailyGoal: [DailyGoalOption] = DailyGoal.allCases.map {
        DailyGoalOption(value: $0, label: OnboardingQuestions.label(for: $0))
    }

    static func label(for goal: DailyGoal) -> String {
        switch goal {
        case .one: String(localized: "1 lesson a day (about 5 min)", comment: "Onboarding daily goal option.")
        case .two: String(localized: "2 lessons a day (about 10 min)", comment: "Onboarding daily goal option.")
        case .three: String(localized: "3 lessons a day (about 15 min)", comment: "Onboarding daily goal option.")
        }
    }
}

private struct QuestionPreview: View {
    @State private var selection: DailyGoal? = .two

    var body: some View {
        NavigationStack {
            OnboardingQuestionView(
                question: "Pick a daily goal.",
                options: OnboardingQuestions.dailyGoal,
                selection: $selection,
                progress: 0.4
            ) {}
        }
    }
}

#Preview("Light") { QuestionPreview() }

#Preview("Dark") { QuestionPreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { QuestionPreview().dynamicTypeSize(.accessibility5) }
