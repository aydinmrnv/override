import DesignSystem
import Grading
import Models
import SwiftUI

/// Predict the Output (docs/19-screens.md, S16): read the code, pick what it prints.
struct PredictOutputExerciseView: ExerciseView {
    private let item: PredictOutput
    private let onAnswer: (AnswerResult) -> Void

    @State private var selection: Int?
    @State private var result: AnswerResult?

    init(item: PredictOutput, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
    }

    var body: some View {
        ExerciseScaffold(
            prompt: Text("What does this print?"),
            canCheck: selection != nil,
            isAnswered: result != nil,
            onCheck: check
        ) {
            CodeBlock(item.payload.code, language: item.language.codeLanguage)
        } answer: {
            VStack(spacing: Spacing.xs) {
                ForEach(Array(item.payload.options.enumerated()), id: \.offset) { index, option in
                    OptionCard(
                        option,
                        marker: OptionMarker.letter(for: index),
                        status: status(of: index),
                        style: .code,
                        accessibilityLabel: Text("Option \(OptionMarker.letter(for: index)): \(spoken(option))")
                    ) {
                        selection = index
                    }
                }
            }
            .disabled(result != nil)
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

    private func status(of index: Int) -> OptionCard.Status {
        guard let result else { return index == selection ? .selected : .idle }
        if case .option(let answerIndex, _) = result.correctAnswer, answerIndex == index { return .correct }
        return index == selection ? .incorrect : .idle
    }

    /// Output read literally: symbols as words ("quote 22 quote"), one line at a time.
    private func spoken(_ option: String) -> String {
        option
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { CodeSpeech.spokenText(for: String($0), language: item.language.codeLanguage) }
            .joined(separator: ". ")
    }
}

/// Letters for option cards: A, B, C, D.
nonisolated enum OptionMarker {
    static func letter(for index: Int) -> String {
        guard let scalar = Unicode.Scalar(UInt32(65 + index)), index < 26 else { return String(index + 1) }
        return String(Character(scalar))
    }
}

#Preview("Light") {
    PredictOutputExerciseView(item: ExercisePreviewData.predictOutput) { _ in }
}

#Preview("Dark") {
    PredictOutputExerciseView(item: ExercisePreviewData.predictOutput) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    PredictOutputExerciseView(item: ExercisePreviewData.predictOutput) { _ in }
        .dynamicTypeSize(.accessibility5)
}
