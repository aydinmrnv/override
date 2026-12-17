import DesignSystem
import Grading
import Models
import SwiftUI

/// Spot the Hallucination, Find mode (docs/05-exercise-types.md): the AI answered from a source
/// shown in the exercise. Tap every claim the source doesn't support, or "All supported".
struct SpotHallucinationExerciseView: ExerciseView {
    private let item: SpotHallucination
    private let onAnswer: (AnswerResult) -> Void

    @State private var selection: Set<String> = []
    @State private var allSupported = false
    @State private var result: AnswerResult?

    init(item: SpotHallucination, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
    }

    private var payload: SpotHallucinationPayload { item.payload }

    var body: some View {
        ExerciseScaffold(
            prompt: Text("Tap what the AI made up."),
            canCheck: allSupported || !selection.isEmpty,
            isAnswered: result != nil,
            onCheck: check
        ) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                TextPanel(kind: .prompt, text: payload.task, title: Text("You asked"))
                TextPanel(kind: .source, text: payload.source.joinedText)
                if let claim = payload.ai?.claim {
                    TextPanel(kind: .ai, text: claim)
                }
                Text("The AI's answer, one claim per card:")
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.textSecondary)
            }
        } answer: {
            VStack(spacing: Spacing.xs) {
                SpanCards(
                    spans: payload.answer.map { ($0.id, $0.text) },
                    selection: claimSelection,
                    allowsMultiple: true,
                    answer: result == nil ? nil : Set(payload.hallucinationSpanIds)
                )
                OptionCard(String(localized: "All supported"), status: allSupportedStatus) {
                    allSupported.toggle()
                    if allSupported { selection = [] }
                }
                .disabled(result != nil)
                if result != nil, let caught = payload.ai?.caughtLine {
                    TextPanel(kind: .ai, text: caught)
                }
            }
        }
        .haptic(.selection, trigger: selection)
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    /// Tapping a claim clears "All supported".
    private var claimSelection: Binding<Set<String>> {
        Binding(
            get: { selection },
            set: { newValue in
                selection = newValue
                if !newValue.isEmpty { allSupported = false }
            }
        )
    }

    private var allSupportedStatus: OptionCard.Status {
        guard result != nil else { return allSupported ? .selected : .idle }
        if payload.hallucinationSpanIds.isEmpty { return .correct }
        return allSupported ? .incorrect : .idle
    }

    private func check() {
        guard allSupported || !selection.isEmpty, result == nil else { return }
        let graded = grade(item, selectedSpanIds: selection, allSupported: allSupported)
        result = graded
        onAnswer(graded)
    }
}

#Preview("Light") {
    SpotHallucinationExerciseView(item: PromptingPreviewData.spotHallucination) { _ in }
}

#Preview("Dark, largest type") {
    SpotHallucinationExerciseView(item: PromptingPreviewData.spotHallucination) { _ in }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
