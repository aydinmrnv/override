import DesignSystem
import Grading
import Models
import SwiftUI

/// Tap the Line (docs/19-screens.md, S17): tap the line (or lines) the prompt asks for.
struct TapTheLineExerciseView: ExerciseView {
    private let item: TapTheLine
    private let onAnswer: (AnswerResult) -> Void

    @State private var selection: Set<Int> = []
    @State private var result: AnswerResult?

    init(item: TapTheLine, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
    }

    var body: some View {
        ExerciseScaffold(
            prompt: Text(verbatim: item.payload.prompt),
            canCheck: !selection.isEmpty,
            isAnswered: result != nil,
            onCheck: check
        ) {
            if item.payload.allowsMultipleSelection && result == nil {
                Text("Tap every line that applies.")
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.textSecondary)
            }
            CodeBlock(item.payload.code, language: item.language.codeLanguage, mode: mode, rowMinHeight: Size.minTouchTarget)
        } answer: {
            EmptyView()
        }
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    private var mode: CodeBlock.Mode {
        guard let result, case .lines(let answerLines) = result.correctAnswer else {
            return .tappableLines(selection: $selection, allowsMultiple: item.payload.allowsMultipleSelection)
        }
        // Correct lines get the success highlight, wrong picks the error highlight.
        let correct = answerLines.map(LineHighlight.fixed)
        let wrong = selection.subtracting(answerLines).sorted().map(LineHighlight.bug)
        return .highlight(correct + wrong)
    }

    private func check() {
        guard !selection.isEmpty, result == nil else { return }
        let graded = grade(item, selectedLines: selection)
        result = graded
        onAnswer(graded)
    }
}

#Preview("Light") {
    TapTheLineExerciseView(item: ExercisePreviewData.tapTheLine) { _ in }
}

#Preview("Dark") {
    TapTheLineExerciseView(item: ExercisePreviewData.tapTheLine) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    TapTheLineExerciseView(item: ExercisePreviewData.tapTheLine) { _ in }
        .dynamicTypeSize(.accessibility5)
}
