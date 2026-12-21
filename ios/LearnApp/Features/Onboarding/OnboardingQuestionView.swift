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
    let progress: Double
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

/// The S3 questions and their answer labels.
enum OnboardingQuestions {
    typealias FrequencyOption = OnboardingQuestionView<AIUseFrequency>.Option
    typealias PurposeOption = OnboardingQuestionView<AIUsePurpose>.Option
    typealias DailyGoalOption = OnboardingQuestionView<DailyGoal>.Option

    static let frequency: [FrequencyOption] = AIUseFrequency.allCases.map {
        FrequencyOption(value: $0, label: OnboardingQuestions.label(for: $0))
    }

    /// `writing` is no longer offered, but still decodes for people who picked it earlier.
    static let purpose: [PurposeOption] = [AIUsePurpose.coding, .work, .school, .everyday].map {
        PurposeOption(value: $0, label: OnboardingQuestions.label(for: $0))
    }

    static let dailyGoal: [DailyGoalOption] = DailyGoal.allCases.map {
        DailyGoalOption(value: $0, label: OnboardingQuestions.label(for: $0))
    }

    static func label(for frequency: AIUseFrequency) -> String {
        switch frequency {
        case .everyDay: String(localized: "Every day", comment: "Onboarding: how often you code with AI.")
        case .fewTimesAWeek: String(localized: "A few times a week", comment: "Onboarding: how often you code with AI.")
        case .nowAndThen: String(localized: "Now and then", comment: "Onboarding: how often you code with AI.")
        case .hardlyEver: String(localized: "Hardly ever", comment: "Onboarding: how often you code with AI.")
        }
    }

    static func label(for purpose: AIUsePurpose) -> String {
        switch purpose {
        case .work: String(localized: "Software at my job", comment: "Onboarding: what you want to build.")
        case .school: String(localized: "Projects for school or a course", comment: "Onboarding: what you want to build.")
        case .writing: String(localized: "Writing", comment: "Onboarding: what you want to build.")
        case .coding: String(localized: "My own app or side project", comment: "Onboarding: what you want to build.")
        case .everyday: String(localized: "Not sure yet, I want to learn", comment: "Onboarding: what you want to build.")
        }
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
    @State private var selection: AIUseFrequency? = .fewTimesAWeek

    var body: some View {
        NavigationStack {
            OnboardingQuestionView(
                question: "How often do you code with AI?",
                options: OnboardingQuestions.frequency,
                selection: $selection,
                progress: 0.4
            ) {}
        }
    }
}

#Preview("Light") { QuestionPreview() }

#Preview("Dark") { QuestionPreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { QuestionPreview().dynamicTypeSize(.accessibility5) }
