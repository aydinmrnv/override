import DesignSystem
import Models
import SwiftUI

/// One plan question on its own page, in onboarding and in Profile's "Lesson plan".
struct PlanQuestionView: View {
    let question: PlanQuestion
    @Binding var draft: PlanDraft
    let progress: Double?
    let onContinue: () -> Void

    var body: some View {
        switch question {
        case .experience:
            OnboardingQuestionView<BuildExperience>(
                question: "What have you built so far?",
                options: BuildExperience.allCases.map { .init(value: $0, label: PlanAnswerLabels.label(for: $0)) },
                selection: $draft.experience, progress: progress, onContinue: onContinue
            )
        case .aiUse:
            OnboardingQuestionView<AICodingUse>(
                question: "How do you use AI to write code?",
                options: AICodingUse.allCases.map { .init(value: $0, label: PlanAnswerLabels.label(for: $0)) },
                selection: $draft.aiUse, progress: progress, onContinue: onContinue
            )
        case .goal:
            OnboardingQuestionView<PlanGoal>(
                question: "What do you want most?",
                options: PlanGoal.allCases.map { .init(value: $0, label: PlanAnswerLabels.label(for: $0)) },
                selection: $draft.goal, progress: progress, onContinue: onContinue
            )
        case .knownTopics:
            KnownTopicsView(known: $draft.knownTopics, progress: progress, onContinue: onContinue)
        }
    }
}

/// "Which of these could you explain to a friend?": any number of topics, or none.
private struct KnownTopicsView: View {
    @Binding var known: Set<PlanTopic>?
    let progress: Double?
    let onContinue: () -> Void

    var body: some View {
        OnboardingScaffold(progress: progress) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Which of these could you explain to a friend?")
                    .font(LearnFont.prompt)
                    .foregroundStyle(LearnColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("Pick all that fit. Lessons you know become optional.")
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: Spacing.xs) {
                ForEach(PlanTopic.askedAbout, id: \.self) { topic in
                    OptionCard(PlanAnswerLabels.label(for: topic), status: known?.contains(topic) == true ? .selected : .idle) {
                        toggle(topic)
                    }
                }
                OptionCard(
                    String(localized: "None of these yet", comment: "Plan question: what you could explain to a friend."),
                    status: known?.isEmpty == true ? .selected : .idle
                ) { known = [] }
            }
            .haptic(.selection, trigger: known)
        } footer: {
            PrimaryButton("Continue", action: onContinue)
                .disabled(known == nil)
        }
    }

    private func toggle(_ topic: PlanTopic) {
        var topics = known ?? []
        if topics.remove(topic) == nil { topics.insert(topic) }
        // Nothing picked is not the same as "None of these yet".
        known = topics.isEmpty ? nil : topics
    }
}

private struct PlanQuestionPreview: View {
    let question: PlanQuestion
    @State private var draft = PlanDraft(experience: .somethingSmall, knownTopics: [.web])

    var body: some View {
        NavigationStack { PlanQuestionView(question: question, draft: $draft, progress: 0.4) {} }
    }
}

#Preview("Light") { PlanQuestionPreview(question: .knownTopics) }

#Preview("Dark") { PlanQuestionPreview(question: .experience).preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { PlanQuestionPreview(question: .knownTopics).dynamicTypeSize(.accessibility5) }
