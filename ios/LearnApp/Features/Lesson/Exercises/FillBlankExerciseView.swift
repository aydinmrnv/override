import DesignSystem
import Grading
import Models
import SwiftUI

/// Fill the Blank (docs/05-exercise-types.md, docs/19-screens.md S18): a prompt (or code, in AI
/// for Coding) with blanks, and a word bank of chips. Tap a chip to fill the selected blank, or
/// the first empty one. Tap a filled blank to send its chip back. Check is enabled when every
/// blank is filled.
struct FillBlankExerciseView: ExerciseView {
    private let item: FillBlank
    private let onAnswer: (AnswerResult) -> Void

    /// Blank index to the word bank index placed there. Bank indices keep repeated tokens apart.
    @State private var placed: [Int: Int] = [:]
    @State private var targetBlank: Int?
    @State private var result: AnswerResult?

    init(item: FillBlank, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
    }

    private var payload: FillBlankPayload { item.payload }

    var body: some View {
        ExerciseScaffold(
            prompt: payload.prompt.map { Text(verbatim: $0) } ?? Text("Fill in the blanks."),
            canCheck: payload.blanks.indices.allSatisfy { placed[$0] != nil },
            isAnswered: result != nil,
            onCheck: check
        ) {
            if let code = payload.code {
                CodeBlock(code, language: item.language.codeLanguage, mode: .blanks(fillsBinding, results: results))
            } else {
                BlankedText(
                    segments: FillBlankSegment.parse(payload.text ?? ""),
                    blankCount: payload.blanks.count,
                    fills: fills,
                    targetBlank: targetBlank,
                    results: results,
                    onTapBlank: tapBlank
                )
            }
        } answer: {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Word bank")
                    .font(LearnFont.footnote.weight(.semibold))
                    .foregroundStyle(LearnColor.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                FlowLayout {
                    ForEach(Array(payload.wordBank.enumerated()), id: \.offset) { index, token in
                        TokenChip(
                            token,
                            style: payload.code == nil ? .text : .code,
                            isUsed: placed.values.contains(index),
                            accessibilityLabel: Text("Insert \(token)")
                        ) {
                            insert(bankIndex: index)
                        }
                    }
                }
                // Not `disabled`, which would fade the used chips below readable contrast.
                .allowsHitTesting(result == nil)
                .accessibilityHidden(result != nil)
            }
        }
        .haptic(.selection, trigger: placed)
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    /// Blank index to token text.
    private var fills: [Int: String] {
        placed.compactMapValues { payload.wordBank.indices.contains($0) ? payload.wordBank[$0] : nil }
    }

    /// CodeBlock reads fills as text and clears a blank by setting it to nil.
    private var fillsBinding: Binding<[Int: String]> {
        Binding(
            get: { fills },
            set: { newValue in
                guard result == nil else { return }
                placed = placed.filter { newValue[$0.key] != nil }
            }
        )
    }

    /// Whether each blank is right, once checked.
    private var results: [Int: Bool] {
        guard result != nil else { return [:] }
        var out: [Int: Bool] = [:]
        for (index, blank) in payload.blanks.enumerated() {
            out[index] = fills[index].map(blank.accepted.contains) == true
        }
        return out
    }

    private func tapBlank(_ index: Int) {
        guard result == nil else { return }
        if placed[index] != nil {
            placed[index] = nil
            targetBlank = index
        } else {
            targetBlank = targetBlank == index ? nil : index
        }
    }

    private func insert(bankIndex: Int) {
        guard result == nil, !placed.values.contains(bankIndex) else { return }
        let target = targetBlank.flatMap { placed[$0] == nil ? $0 : nil }
            ?? payload.blanks.indices.first { placed[$0] == nil }
        guard let target else { return }
        placed[target] = bankIndex
        targetBlank = payload.blanks.indices.first { placed[$0] == nil }
    }

    private func check() {
        guard result == nil else { return }
        let graded = grade(item, fills: fills)
        result = graded
        onAnswer(graded)
    }
}

#Preview("Prompt, light") {
    FillBlankExerciseView(item: StepPreviewData.fillBlankText) { _ in }
}

#Preview("Code, dark, largest type") {
    FillBlankExerciseView(item: StepPreviewData.fillBlankCode) { _ in }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}

#Preview("Prompt, dark, largest type") {
    FillBlankExerciseView(item: StepPreviewData.fillBlankText) { _ in }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
