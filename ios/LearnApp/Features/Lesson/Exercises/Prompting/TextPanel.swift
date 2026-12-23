import DesignSystem
import Grading
import Models
import SwiftUI

/// A block of content text: a prompt you would send, an AI answer, or a source document.
/// Content text is shown verbatim (it comes from content packs, not the String Catalog).
struct TextPanel: View {
    enum Kind {
        /// Something the learner (or a user) sends to the AI.
        case prompt
        /// Text the AI wrote. Shows the AI badge.
        case ai
        /// A source document the AI's answer must be checked against.
        case source
    }

    let kind: Kind
    let text: String
    var title: Text?

    @Environment(\.isOnStage) private var isOnStage

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            header
            Text(verbatim: text)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(Spacing.card)
        .background(background, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .overlay {
            if kind == .ai || !isOnStage {
                RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                    .strokeBorder(outlineColor, style: outlineStyle)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var header: some View {
        switch kind {
        case .ai:
            HStack(spacing: Spacing.xs) {
                AIBadge()
                    .accessibilityHidden(true)
                (title ?? Text("AI said this"))
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
            }
        case .prompt:
            (title ?? Text("Prompt"))
                .font(LearnFont.footnote.weight(.semibold))
                .foregroundStyle(LearnColor.textSecondary)
        case .source:
            (title ?? Text("Source"))
                .font(LearnFont.footnote.weight(.semibold))
                .foregroundStyle(LearnColor.textSecondary)
        }
    }

    /// Confident mode (docs/11-design.md, "AI badge and the two modes"): AI text gets a
    /// dashed outline that says "check this". Everything else keeps the solid hairline, or
    /// none on the stage.
    private var outlineColor: Color {
        kind == .ai ? LearnColor.textTertiary : LearnColor.border
    }

    private var outlineStyle: StrokeStyle {
        kind == .ai
            ? StrokeStyle(lineWidth: Size.borderWidth, dash: [Spacing.xxs, Spacing.xxs])
            : StrokeStyle(lineWidth: Size.borderWidth)
    }

    private var background: Color {
        if isOnStage { return LearnColor.stagePanel }
        return kind == .source ? LearnColor.surface : LearnColor.surfaceElevated
    }
}

extension Array where Element == TextSpan {
    /// The spans as one text, with paragraph breaks where a span starts one.
    var joinedText: String {
        var out = ""
        for span in self {
            if span.startsParagraph == true, !out.isEmpty { out += "\n\n" }
            out += span.text
        }
        return out
    }
}

/// Option card status from a graded result, shared by the choice-based prompting views.
func choiceStatus(index: Int, selection: Int?, result: AnswerResult?) -> OptionCard.Status {
    guard let result else { return index == selection ? .selected : .idle }
    if case .option(let answerIndex, _) = result.correctAnswer, answerIndex == index { return .correct }
    return index == selection ? .incorrect : .idle
}

#Preview("Panels") {
    VStack(spacing: Spacing.sm) {
        TextPanel(kind: .prompt, text: "Summarize this report for my team in 3 bullets.")
        TextPanel(kind: .ai, text: "Here is a summary. Costs fell by 40%.")
        TextPanel(kind: .source, text: "The report says costs fell by 12% in 2025.")
    }
    .padding()
}
