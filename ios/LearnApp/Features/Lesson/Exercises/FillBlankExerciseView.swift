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
                CodeBlock(code, language: item.language.codeLanguage, mode: .blanks(fillsBinding))
                    .disabled(result != nil)
            } else {
                BlankedText(
                    segments: FillBlankSegment.parse(payload.text ?? ""),
                    blankCount: payload.blanks.count,
                    fills: fills,
                    targetBlank: targetBlank,
                    outcomes: outcomes,
                    onTapBlank: tapBlank
                )
                .disabled(result != nil)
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
            set: { newValue in placed = placed.filter { newValue[$0.key] != nil } }
        )
    }

    private var outcomes: [Int: PickOutcome] {
        guard result != nil else { return [:] }
        var out: [Int: PickOutcome] = [:]
        for (index, blank) in payload.blanks.enumerated() {
            out[index] = fills[index].map(blank.accepted.contains) == true ? .correct : .incorrect
        }
        return out
    }

    private func tapBlank(_ index: Int) {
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

/// A prompt with inline blank slots, wrapping like a paragraph. VoiceOver reads the whole
/// prompt as one element, blanks included ("blank 1 of 2, empty"), with actions to clear a blank,
/// the same way `CodeBlock` reads code with blanks.
private struct BlankedText: View {
    let segments: [FillBlankSegment]
    let blankCount: Int
    let fills: [Int: String]
    let targetBlank: Int?
    let outcomes: [Int: PickOutcome]
    let onTapBlank: (Int) -> Void

    private enum Piece: Hashable {
        case word(String)
        case blank(Int)
    }

    private var pieces: [Piece] {
        segments.flatMap { segment -> [Piece] in
            switch segment {
            case .text(let text): text.split(whereSeparator: \.isWhitespace).map { .word(String($0)) }
            case .blank(let index): [.blank(index)]
            }
        }
    }

    var body: some View {
        FlowLayout(spacing: Spacing.xxs, lineSpacing: Spacing.xxs) {
            ForEach(Array(pieces.enumerated()), id: \.offset) { _, piece in
                switch piece {
                case .word(let word):
                    Text(verbatim: word)
                        .font(LearnFont.body)
                        .foregroundStyle(LearnColor.textPrimary)
                case .blank(let index):
                    BlankSlot(
                        token: fills[index],
                        isTarget: targetBlank == index && fills[index] == nil,
                        outcome: outcomes[index]
                    ) {
                        onTapBlank(index)
                    }
                }
            }
        }
        .padding(Spacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                .strokeBorder(LearnColor.border, lineWidth: Size.borderWidth)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spokenText))
        .accessibilityActions {
            ForEach(fills.keys.sorted(), id: \.self) { index in
                Button(String(localized: "Clear blank \(index + 1)", comment: "VoiceOver action that empties a Fill the Blank slot.")) {
                    onTapBlank(index)
                }
            }
        }
    }

    private var spokenText: String {
        pieces.map { piece -> String in
            switch piece {
            case .word(let word):
                return word
            case .blank(let index):
                if let token = fills[index] {
                    let state = String(localized: "Blank \(index + 1), filled with \(token)", comment: "VoiceOver: a filled Fill the Blank slot.")
                    switch outcomes[index] {
                    case .correct: return state + ", " + String(localized: "Correct")
                    case .incorrect: return state + ", " + String(localized: "Incorrect")
                    case nil: return state
                    }
                }
                return String(localized: "Blank \(index + 1) of \(blankCount), empty", comment: "VoiceOver: an empty Fill the Blank slot.")
            }
        }.joined(separator: " ")
    }
}

/// One inline blank: an empty dashed slot, or the placed chip. Result icons pair with color.
private struct BlankSlot: View {
    let token: String?
    let isTarget: Bool
    let outcome: PickOutcome?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.xxs) {
                Text(verbatim: token ?? "")
                    .font(LearnFont.body.weight(.semibold))
                    .foregroundStyle(LearnColor.textPrimary)
                if let outcome {
                    Image(systemName: outcome == .correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(outcome == .correct ? LearnColor.success : LearnColor.error)
                }
            }
            .padding(.horizontal, Spacing.xs)
            .frame(minWidth: Size.minTouchTarget * 2, minHeight: Size.minTouchTarget)
            .background(fill, in: shape)
            .overlay { shape.strokeBorder(stroke, style: StrokeStyle(lineWidth: lineWidth, dash: token == nil ? [Spacing.xxs, Spacing.xxs] : [])) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Radius.small, style: .continuous) }

    private var stroke: Color {
        switch outcome {
        case .correct: LearnColor.success
        case .incorrect: LearnColor.error
        case nil: isTarget ? LearnColor.accent : LearnColor.textTertiary
        }
    }

    private var lineWidth: CGFloat { isTarget || outcome != nil ? OptionCardMetrics.emphasisBorderWidth : Size.borderWidth }

    private var fill: Color {
        switch outcome {
        case .correct: LearnColor.success.opacity(OptionCardMetrics.tintOpacity)
        case .incorrect: LearnColor.error.opacity(OptionCardMetrics.tintOpacity)
        case nil: token == nil ? Color.clear : LearnColor.surfaceElevated
        }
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
