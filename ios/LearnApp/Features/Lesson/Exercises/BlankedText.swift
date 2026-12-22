import DesignSystem
import Models
import SwiftUI

/// A prompt with inline blank slots, wrapping like a paragraph. VoiceOver reads the whole
/// prompt as one element, blanks included ("blank 1 of 2, empty"), with actions to clear a blank,
/// the same way `CodeBlock` reads code with blanks.
struct BlankedText: View {
    let segments: [FillBlankSegment]
    let blankCount: Int
    let fills: [Int: String]
    let targetBlank: Int?
    /// Whether each blank is right. Empty before checking.
    let results: [Int: Bool]
    let onTapBlank: (Int) -> Void

    /// The gap between words, about one space in the body font at every text size.
    @ScaledMetric(relativeTo: .body) private var wordSpacing = BlankedTextMetrics.wordSpacing

    private var units: [[FillBlankSegment]] { FillBlankSegment.units(segments) }

    var body: some View {
        FlowLayout(spacing: wordSpacing, lineSpacing: Spacing.xxs) {
            ForEach(Array(units.enumerated()), id: \.offset) { _, unit in
                HStack(alignment: .lastTextBaseline, spacing: 0) {
                    ForEach(Array(unit.enumerated()), id: \.offset) { _, piece in
                        view(for: piece)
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
            ForEach(results.isEmpty ? fills.keys.sorted() : [], id: \.self) { index in
                Button(String(localized: "Clear blank \(index + 1)", comment: "VoiceOver action that empties a Fill the Blank slot.")) {
                    onTapBlank(index)
                }
            }
        }
    }

    @ViewBuilder private func view(for piece: FillBlankSegment) -> some View {
        switch piece {
        case .text(let word):
            Text(verbatim: word)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
                // Next to a long filled blank, the blank wraps and not its comma.
                .layoutPriority(1)
        case .blank(let index):
            BlankSlot(fills[index], status: status(of: index), onTap: results.isEmpty ? { onTapBlank(index) } : nil)
        }
    }

    private func status(of index: Int) -> BlankSlot.Status {
        if let isCorrect = results[index] { return isCorrect ? .correct : .incorrect }
        return targetBlank == index && fills[index] == nil ? .next : .idle
    }

    private var spokenText: String {
        units.map { unit in unit.map(spoken).joined() }.joined(separator: " ")
    }

    private func spoken(_ piece: FillBlankSegment) -> String {
        switch piece {
        case .text(let word):
            return word
        case .blank(let index):
            guard let token = fills[index] else {
                return String(localized: "Blank \(index + 1) of \(blankCount), empty", comment: "VoiceOver: an empty Fill the Blank slot.")
            }
            let state = String(localized: "Blank \(index + 1), filled with \(token)", comment: "VoiceOver: a filled Fill the Blank slot.")
            guard let isCorrect = results[index] else { return state }
            return state + ", " + (isCorrect ? String(localized: "Correct") : String(localized: "Incorrect"))
        }
    }
}

enum BlankedTextMetrics {
    /// One space in the body font at the default text size.
    static let wordSpacing: CGFloat = 5
}
