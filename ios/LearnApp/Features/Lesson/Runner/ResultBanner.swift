import DesignSystem
import Grading
import Models
import SwiftUI

/// The result of a graded exercise (docs/19-screens.md, S15). Slides up from the bottom
/// and pushes the exercise up, so what it judges can always be scrolled above it. Shows only
/// what `Grading` decided. Long text scrolls inside the banner; Continue is always in view, in
/// the same place as the exercise's Check button.
struct ResultBanner: View {
    /// The most of the step area the banner may take.
    static let maxShareOfStep: CGFloat = 0.7

    let result: AnswerResult
    /// Picks one of the rotating titles. The runner passes the answer count.
    let variant: Int
    /// The guide this exercise is based on. `nil` hides the link.
    var source: BasedOn? = nil
    /// Reopens the teach card before this exercise ("Review the idea",
    /// docs/05-exercise-types.md). `nil` hides the button.
    var onReviewIdea: (() -> Void)? = nil
    /// The tallest the banner may get, so part of the exercise stays in view.
    var maxHeight: CGFloat = .infinity
    let onContinue: () -> Void

    @State private var showsAlternate = false
    @AccessibilityFocusState private var titleFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ResultBannerLayout(maxHeight: maxHeight) {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    message
                    links
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.top, Spacing.card)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicatorsFlash(onAppear: true)
            PrimaryButton("Continue", action: onContinue)
                .padding(.horizontal, Spacing.screen)
                .padding(.vertical, Spacing.xs)
        }
        .background(LearnColor.surfaceElevated)
        .overlay(alignment: .top) {
            Rectangle().fill(tint).frame(height: OptionCardMetrics.emphasisBorderWidth)
        }
        .onAppear(perform: announce)
    }

    private var message: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                Image(systemName: result.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                Text(ResultBannerCopy.title(isCorrect: result.isCorrect, variant: variant))
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($titleFocused)
            }
            if !result.isCorrect {
                Text(ResultBannerCopy.correctAnswer(result.correctAnswer))
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(verbatim: shownExplanation)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .id(showsAlternate)
                .transition(.opacity)
        }
    }

    /// The actions share a row when they fit, and the source sits below them.
    private var links: some View {
        VStack(alignment: .leading, spacing: 0) {
            if result.altExplanation != nil || onReviewIdea != nil {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.md) { actions }
                    VStack(alignment: .leading, spacing: 0) { actions }
                }
                .buttonStyle(.learnText(alignment: .leading))
            }
            if let source {
                Link(destination: source.url) {
                    Text("Based on \(source.label)", comment: "Link to the source a teach card or exercise is grounded in.")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.accent)
                        .multilineTextAlignment(.leading)
                        .frame(minWidth: Size.minTouchTarget, minHeight: Size.minTouchTarget, alignment: .leading)
                        .contentShape(Rectangle())
                }
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        if result.altExplanation != nil {
            Button(showsAlternate ? "Show original" : "Explain differently") {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: Motion.quick)) {
                    showsAlternate.toggle()
                }
            }
        }
        if let onReviewIdea {
            Button("Review the idea", action: onReviewIdea)
        }
    }

    private var tint: Color { result.isCorrect ? LearnColor.success : LearnColor.error }

    private var shownExplanation: String {
        showsAlternate ? (result.altExplanation ?? result.explanation) : result.explanation
    }

    private func announce() {
        let status = result.isCorrect
            ? String(localized: "Correct.", comment: "VoiceOver status before the result banner title after a right answer.")
            : String(localized: "Incorrect.", comment: "VoiceOver status before the result banner title after a wrong answer.")
        let title = String(localized: ResultBannerCopy.title(isCorrect: result.isCorrect, variant: variant))
        AccessibilityNotification.Announcement("\(status) \(title) \(result.explanation)").post()
        titleFocused = true
    }
}

/// Stacks the banner's scrolling text over its fixed footer. The text takes the height it
/// needs, and only starts to scroll when the banner would pass `maxHeight`.
nonisolated private struct ResultBannerLayout: Layout {
    let maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let heights = heights(width: proposal.width, subviews: subviews)
        let width = proposal.width ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        return CGSize(width: width, height: heights.reduce(0, +))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for (subview, height) in zip(subviews, heights(width: bounds.width, subviews: subviews)) {
            subview.place(at: CGPoint(x: bounds.minX, y: y), proposal: ProposedViewSize(width: bounds.width, height: height))
            y += height
        }
    }

    /// A scroll view's ideal height is its content height.
    private func heights(width: CGFloat?, subviews: Subviews) -> [CGFloat] {
        let ideal = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        guard ideal.count == 2 else { return ideal }
        return [min(ideal[0], max(0, maxHeight - ideal[1])), ideal[1]]
    }
}

/// Banner copy (docs/19-screens.md, S15). Titles rotate, kept short.
enum ResultBannerCopy {
    static func title(isCorrect: Bool, variant: Int) -> LocalizedStringResource {
        let titles: [LocalizedStringResource] = isCorrect
            ? ["Nice. You caught it.", "Correct.", "Exactly."]
            : ["Not quite.", "Close, but no."]
        return titles[abs(variant) % titles.count]
    }

    static func correctAnswer(_ answer: AnswerResult.CorrectAnswer) -> LocalizedStringResource {
        switch answer {
        case .option(_, let text):
            return "Answer: \(text)"
        case .lines(let lines) where lines.count == 1:
            return "Answer: line \(lines[0] + 1)"
        case .lines(let lines):
            let numbers = lines.map { String($0 + 1) }.formatted(.list(type: .and))
            return "Answer: lines \(numbers)"
        case .text(let text):
            return "Answer: \(text)"
        case .move(let number, let text):
            return "Move \(number): \(text)"
        case .allSupported:
            return "Answer: every claim is in the source."
        }
    }
}

private let previewWrong = AnswerResult(
    exerciseId: "po_preview",
    isCorrect: false,
    correctAnswer: .option(index: 1, text: "22"),
    explanation: "When one side of + is a string, JavaScript joins the values as text.",
    altExplanation: "A string plus a number gives a longer string."
)

private let previewRight = AnswerResult(
    exerciseId: "ttl_preview",
    isCorrect: true,
    correctAnswer: .lines([0]),
    explanation: "The first line creates count and gives it its starting value of 1.",
    altExplanation: nil
)

private let previewSource = URL(string: "https://code.claude.com/docs/en/best-practices").map {
    BasedOn(label: "Claude Code Docs: Best practices", url: $0)
}

#Preview("Light") {
    VStack { Spacer(); ResultBanner(result: previewWrong, variant: 0, source: previewSource, onReviewIdea: {}) {} }
        .background(LearnColor.background)
}

#Preview("Dark") {
    VStack { Spacer(); ResultBanner(result: previewRight, variant: 1) {} }
        .background(LearnColor.background)
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    VStack { Spacer(); ResultBanner(result: previewWrong, variant: 1, source: previewSource, onReviewIdea: {}, maxHeight: 500) {} }
        .background(LearnColor.background)
        .dynamicTypeSize(.accessibility5)
}
