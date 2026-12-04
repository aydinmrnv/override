import DesignSystem
import Grading
import SwiftUI

/// Temporary (M2) correct/incorrect banner for the sample lesson. The real `ResultBanner`
/// (docs/19-screens.md, S15) arrives with the lesson runner in M3.
struct DebugResultBanner: View {
    let result: AnswerResult
    let onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: Spacing.xs) {
                Image(systemName: result.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                title
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
            }
            if !result.isCorrect {
                correctAnswer
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.textPrimary)
            }
            Text(verbatim: result.explanation)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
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

    private var title: Text {
        result.isCorrect ? Text("Correct.") : Text("Not quite.")
    }

    private var correctAnswer: Text {
        switch result.correctAnswer {
        case .option(_, let text):
            return Text("Answer: \(text)")
        case .lines(let lines) where lines.count == 1:
            return Text("Answer: line \(lines[0] + 1)")
        case .lines(let lines):
            let numbers = lines.map { String($0 + 1) }.formatted(.list(type: .and))
            return Text("Answer: lines \(numbers)")
        }
    }

    private func announce() {
        let status = result.isCorrect
            ? String(localized: "Correct.", comment: "Result banner title after a correct answer.")
            : String(localized: "Not quite.", comment: "Result banner title after a wrong answer.")
        AccessibilityNotification.Announcement("\(status) \(result.explanation)").post()
    }
}
