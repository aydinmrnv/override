import DesignSystem
import Grading
import Models
import SwiftUI

/// Tap the Part (docs/05-exercise-types.md): tap the sentence or phrase the prompt asks for.
/// Each part is its own card, so VoiceOver and Switch Control reach every part directly.
struct TapThePartExerciseView: ExerciseView {
    private let item: TapThePart
    private let onAnswer: (AnswerResult) -> Void

    @State private var selection: Set<String> = []
    @State private var result: AnswerResult?

    init(item: TapThePart, onAnswer: @escaping (AnswerResult) -> Void) {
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
            if item.payload.allowsMultiple && result == nil {
                Text("Tap every part that applies.")
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.textSecondary)
            }
        } answer: {
            SpanCards(
                spans: item.payload.spans.map { ($0.id, $0.text) },
                selection: $selection,
                allowsMultiple: item.payload.allowsMultiple,
                answer: result == nil ? nil : Set(item.payload.answerSpanIds)
            )
        }
        .haptic(.selection, trigger: selection)
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    private func check() {
        guard !selection.isEmpty, result == nil else { return }
        let graded = grade(item, selectedSpanIds: selection)
        result = graded
        onAnswer(graded)
    }
}

/// Tappable text parts. After checking (`answer` set), correct parts show success and wrong
/// picks show error, always with an icon (OptionCard).
struct SpanCards: View {
    let spans: [(id: String, text: String)]
    @Binding var selection: Set<String>
    let allowsMultiple: Bool
    /// The correct span ids, once graded.
    let answer: Set<String>?

    var body: some View {
        VStack(spacing: Spacing.xs) {
            ForEach(spans, id: \.id) { span in
                OptionCard(span.text, status: status(of: span.id)) {
                    toggle(span.id)
                }
                .accessibilityAddTraits(selection.contains(span.id) ? .isSelected : [])
            }
        }
        .disabled(answer != nil)
    }

    private func toggle(_ id: String) {
        if selection.contains(id) {
            selection.remove(id)
        } else if allowsMultiple {
            selection.insert(id)
        } else {
            selection = [id]
        }
    }

    private func status(of id: String) -> OptionCard.Status {
        guard let answer else { return selection.contains(id) ? .selected : .idle }
        if answer.contains(id) { return .correct }
        return selection.contains(id) ? .incorrect : .idle
    }
}

#Preview("Light") {
    TapThePartExerciseView(item: PromptingPreviewData.tapThePart) { _ in }
}

#Preview("Dark, largest type") {
    TapThePartExerciseView(item: PromptingPreviewData.tapThePart) { _ in }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
