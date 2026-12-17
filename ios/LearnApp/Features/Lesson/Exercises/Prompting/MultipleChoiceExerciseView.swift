import DesignSystem
import Grading
import Models
import SwiftUI

/// Multiple Choice (docs/05-exercise-types.md): a plain-language question with 2 to 4 options.
struct MultipleChoiceExerciseView: ExerciseView {
    private let item: MultipleChoice
    private let onAnswer: (AnswerResult) -> Void

    @State private var selection: Int?
    @State private var result: AnswerResult?

    init(item: MultipleChoice, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
    }

    var body: some View {
        ExerciseScaffold(
            prompt: Text(verbatim: item.payload.prompt),
            canCheck: selection != nil,
            isAnswered: result != nil,
            onCheck: check
        ) {
            EmptyView()
        } answer: {
            ChoiceList(options: item.payload.options, selection: $selection, result: result)
        }
        .haptic(.selection, trigger: selection)
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    private func check() {
        guard let selection, result == nil else { return }
        let graded = grade(item, answerIndex: selection)
        result = graded
        onAnswer(graded)
    }
}

/// Lettered option cards for single-answer choice exercises.
struct ChoiceList: View {
    let options: [String]
    @Binding var selection: Int?
    let result: AnswerResult?

    var body: some View {
        VStack(spacing: Spacing.xs) {
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                OptionCard(
                    option,
                    marker: OptionMarker.letter(for: index),
                    status: choiceStatus(index: index, selection: selection, result: result),
                    accessibilityLabel: Text("Option \(OptionMarker.letter(for: index)): \(option)")
                ) {
                    selection = index
                }
            }
        }
        .disabled(result != nil)
    }
}

#Preview("Light") {
    MultipleChoiceExerciseView(item: PromptingPreviewData.multipleChoice) { _ in }
}

#Preview("Dark, largest type") {
    MultipleChoiceExerciseView(item: PromptingPreviewData.multipleChoice) { _ in }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
