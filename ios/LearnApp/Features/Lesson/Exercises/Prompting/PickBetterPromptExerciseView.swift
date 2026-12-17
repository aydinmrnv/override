import DesignSystem
import Grading
import Models
import SwiftUI

/// Pick the Better Prompt (docs/05-exercise-types.md): pick the prompt, or in follow-up mode the
/// next message, most likely to get the right result. After answering, shows what the right
/// option actually got from a real model when a recorded output exists.
struct PickBetterPromptExerciseView: ExerciseView {
    private let item: PickBetterPrompt
    private let onAnswer: (AnswerResult) -> Void

    @State private var selection: Int?
    @State private var result: AnswerResult?

    init(item: PickBetterPrompt, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
    }

    private var payload: PickBetterPromptPayload { item.payload }

    var body: some View {
        ExerciseScaffold(
            prompt: payload.isFollowUp ? Text("What should you send next?") : Text("Which prompt gets a better result?"),
            canCheck: selection != nil,
            isAnswered: result != nil,
            onCheck: check
        ) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                goal
                if let conversation = payload.conversation {
                    ForEach(Array(conversation.enumerated()), id: \.offset) { _, turn in
                        TextPanel(kind: turn.role == .ai ? .ai : .prompt, text: turn.text, title: turn.role == .ai ? nil : Text("You"))
                    }
                }
            }
        } answer: {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                ChoiceList(options: payload.options, selection: $selection, result: result)
                if result != nil {
                    Text(verbatim: payload.whyBetter)
                        .font(LearnFont.callout)
                        .foregroundStyle(LearnColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let output = payload.recordedOutputs?.first(where: { $0.option == payload.answerIndex }) {
                        TextPanel(kind: .ai, text: output.text, title: Text("What this prompt got"))
                    }
                }
            }
        }
        .haptic(.selection, trigger: selection)
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    private var goal: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text("Goal")
                .font(LearnFont.footnote.weight(.semibold))
                .foregroundStyle(LearnColor.textSecondary)
            Text(verbatim: payload.goal)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func check() {
        guard let selection, result == nil else { return }
        let graded = grade(item, answerIndex: selection)
        result = graded
        onAnswer(graded)
    }
}

#Preview("Single") {
    PickBetterPromptExerciseView(item: PromptingPreviewData.pickBetterPrompt) { _ in }
}

#Preview("Follow-up, dark") {
    PickBetterPromptExerciseView(item: PromptingPreviewData.pickFollowUp) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    PickBetterPromptExerciseView(item: PromptingPreviewData.pickBetterPrompt) { _ in }
        .dynamicTypeSize(.accessibility5)
}
