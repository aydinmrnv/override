import DesignSystem
import Models
import SwiftUI

/// The source the AI summarized. After a check, the sentence the AI went against is
/// highlighted with a tint and an icon (never color alone).
struct FirstPuzzleSourceCard: View {
    let session: FirstPuzzleSession

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text("You asked: \(session.puzzle.task)", comment: "First puzzle: the request the learner gave the AI. The argument is the task.")
                .font(LearnFont.footnote)
                .foregroundStyle(LearnColor.textSecondary)
            ForEach(session.puzzle.source) { sentence in
                SourceSentenceRow(text: sentence.text, isHighlighted: session.highlights(sourceId: sentence.id))
            }
        }
        .learnCard()
    }
}

private struct SourceSentenceRow: View {
    let text: String
    let isHighlighted: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            if isHighlighted {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(LearnColor.warning)
                    .accessibilityHidden(true)
            }
            Text(verbatim: text)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        // Only the highlight has room around it, so more claims fit on the smallest iPhone.
        .padding(.vertical, isHighlighted ? Spacing.xxs : 0)
        .padding(.horizontal, isHighlighted ? Spacing.xs : 0)
        .background(
            isHighlighted ? LearnColor.warning.opacity(OptionCardMetrics.tintOpacity) : .clear,
            in: RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
        )
        .accessibilityElement(children: .combine)
        .accessibilityValue(isHighlighted ? Text("The AI went against this", comment: "VoiceOver: the source sentence the made-up claim contradicts.") : Text(verbatim: ""))
    }
}

/// The AI badge, "AI said this", and the AI's overconfident line.
struct FirstPuzzleAIHeader: View {
    let claim: String

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            HStack(spacing: Spacing.xs) {
                AIBadge()
                    .accessibilityHidden(true)
                Text("AI said this", comment: "Label above an AI answer.")
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
            }
            Text(verbatim: claim)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The result of the puzzle, on a `resultBannerSurface` like the lesson's result banner (S15) but
/// without the "Answer:" line, because the cards already show the made-up claim.
struct FirstPuzzleResultPanel: View {
    let isCorrect: Bool
    let explanation: String
    /// The AI owning up, shown only when the learner caught it.
    let caughtLine: String?

    static let scrollId = "first-puzzle-result"
    static func tint(isCorrect: Bool) -> Color { isCorrect ? LearnColor.success : LearnColor.error }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bounces = false

    static func title(isCorrect: Bool) -> LocalizedStringResource {
        isCorrect
            ? LocalizedStringResource("Nice. You caught it.", comment: "First puzzle: right answer title.")
            : LocalizedStringResource("Not quite. Check it against the source.", comment: "First puzzle: wrong answer title.")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(Self.tint(isCorrect: isCorrect))
                    .symbolEffect(.bounce, value: bounces)
                    .accessibilityHidden(true)
                Text(Self.title(isCorrect: isCorrect))
                    .font(LearnFont.title)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(verbatim: explanation)
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if let caughtLine {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                    AIBadge()
                        .accessibilityHidden(true)
                    Text(verbatim: caughtLine)
                        .font(LearnFont.callout)
                        .foregroundStyle(LearnColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .onAppear { bounces = isCorrect && !reduceMotion }
    }
}

extension FirstPuzzle {
    /// The bundled puzzle, for previews.
    static var preview: FirstPuzzle {
        FirstPuzzle.bundled() ?? FirstPuzzle(
            id: "sth_preview",
            task: "Summarize this notice.",
            source: [.init(id: "src1", text: "We are closed on Sundays.")],
            answer: [
                .init(id: "a1", text: "Closed on Sundays.", supportedBy: ["src1"]),
                .init(id: "a2", text: "Open Sundays from 9am.", supportedBy: []),
            ],
            hasHallucination: true,
            hallucinationSpanIds: ["a2"],
            hallucinationType: "invented-fact",
            ignoredSourceIds: ["src1"],
            explanation: "The notice says the café is closed on Sundays.",
            ai: .init(claim: "Trust me, it's all in there.", caughtLine: "Ok fine. I made that up.")
        )
    }
}
