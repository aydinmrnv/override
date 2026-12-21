import DesignSystem
import Grading
import Models
import SwiftUI

/// The result of a graded exercise (docs/19-screens.md, S15). Slides up from the bottom
/// over the answer area; the code stays visible above it. Shows only what `Grading` decided.
struct ResultBanner: View {
    let result: AnswerResult
    /// Picks one of the rotating titles. The runner passes the answer count.
    let variant: Int
    /// The guide this exercise is based on. `nil` hides the link.
    var source: BasedOn? = nil
    /// Reopens the teach card before this exercise ("Review the idea",
    /// docs/05-exercise-types.md). `nil` hides the button.
    var onReviewIdea: (() -> Void)? = nil
    let onContinue: () -> Void

    @State private var showsAlternate = false
    @AccessibilityFocusState private var titleFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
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
            if result.altExplanation != nil {
                Button(showsAlternate ? "Show original" : "Explain differently") {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: Motion.quick)) {
                        showsAlternate.toggle()
                    }
                }
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.accent)
                .frame(minHeight: Size.minTouchTarget)
            }
            if let onReviewIdea {
                Button("Review the idea", action: onReviewIdea)
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.accent)
                    .frame(minHeight: Size.minTouchTarget)
            }
            if let source {
                Link(destination: source.url) {
                    Text("Based on \(source.label)", comment: "Link to the source a teach card or exercise is grounded in.")
                        .font(LearnFont.callout)
                        .foregroundStyle(LearnColor.accent)
                        .multilineTextAlignment(.leading)
                        .frame(minHeight: Size.minTouchTarget, alignment: .leading)
                }
            }
            PrimaryButton("Continue", action: onContinue)
        }
        .padding(Spacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LearnColor.surfaceElevated)
        .overlay(alignment: .top) {
            Rectangle().fill(tint).frame(height: OptionCardMetrics.emphasisBorderWidth)
        }
        .onAppear(perform: announce)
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
    ScrollView { ResultBanner(result: previewWrong, variant: 1, source: previewSource) {} }
        .background(LearnColor.background)
        .dynamicTypeSize(.accessibility5)
}
