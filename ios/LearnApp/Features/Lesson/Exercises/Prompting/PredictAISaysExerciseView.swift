import DesignSystem
import Grading
import Models
import SwiftUI

/// Predict What the AI Will Say (docs/05-exercise-types.md): read a prompt, pick what the AI
/// will most likely do, then see a real recorded response.
struct PredictAISaysExerciseView: ExerciseView {
    private let item: PredictAISays
    private let onAnswer: (AnswerResult) -> Void

    @State private var selection: Int?
    @State private var result: AnswerResult?

    init(item: PredictAISays, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
    }

    var body: some View {
        ExerciseScaffold(
            prompt: Text(verbatim: item.payload.question),
            canCheck: selection != nil,
            isAnswered: result != nil,
            onCheck: check
        ) {
            TextPanel(kind: .prompt, text: item.payload.spans.joinedText)
        } answer: {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                ChoiceList(options: item.payload.options, selection: $selection, result: result)
                if result != nil {
                    TextPanel(kind: .ai, text: item.payload.recordedOutput.text, title: Text("What the AI actually said"))
                }
            }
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

#Preview("Light") {
    PredictAISaysExerciseView(item: PromptingPreviewData.predictAISays) { _ in }
}

#Preview("Dark, largest type") {
    PredictAISaysExerciseView(item: PromptingPreviewData.predictAISays) { _ in }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
