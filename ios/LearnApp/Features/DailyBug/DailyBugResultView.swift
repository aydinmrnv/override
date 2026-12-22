import DesignSystem
import Models
import SwiftUI

/// How a Daily Catch run ended, for the result screen.
enum DailyBugOutcome: Hashable {
    /// `topPercent` is nil while waiting for the backend.
    case caught(timeMs: Int, topPercent: Int?)
    /// An archive run: no clock, no rank, no share.
    case caughtUntimed
    case gotAway
}

/// The Daily Catch result (docs/19-screens.md, S36), inside the play cover. Its buttons are
/// `DailyBugResultButtons`, pinned under the scroll view. An archive run shows the reveal only:
/// no time, no percentile, no XP, no share.
struct DailyBugResultView: View {
    let puzzle: DailyCatchPuzzle
    let outcome: DailyBugOutcome
    let isOffline: Bool
    let xpEarned: Int

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.sm) { headlineAndXP }
                VStack(alignment: .leading, spacing: Spacing.xs) { headlineAndXP }
            }
            if case .caught(_, let topPercent) = outcome { percentile(topPercent) }
            reveal
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear(perform: announce)
    }

    @ViewBuilder private var headlineAndXP: some View {
        Group {
            switch outcome {
            case .caught(let timeMs, _): Text("Caught in \(DailyCatchFormat.time(ms: timeMs))")
            case .caughtUntimed: Text("Caught it.")
            case .gotAway: Text("Got away this time.")
            }
        }
        .font(LearnFont.largeTitle)
        .foregroundStyle(LearnColor.textPrimary)
        .accessibilityAddTraits(.isHeader)
        if xpEarned > 0 {
            Text("+\(xpEarned) XP")
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, Spacing.xs)
                .background(LearnColor.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(LearnColor.celebration, lineWidth: Size.borderWidth))
        }
    }

    @ViewBuilder private func percentile(_ topPercent: Int?) -> some View {
        if let topPercent {
            Text("Top \(topPercent)%")
                .font(LearnFont.title)
                .foregroundStyle(LearnColor.textPrimary)
        } else if isOffline {
            Text("We'll rank you when you're back online.")
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textSecondary)
        } else {
            Text("Calculating...")
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textSecondary)
                .redacted(reason: .placeholder)
        }
    }

    @ViewBuilder private var reveal: some View {
        switch puzzle {
        case .hallucination(let item):
            let ids = Set(item.payload.hallucinationSpanIds)
            let claim = item.payload.answer.filter { ids.contains($0.id) }.map(\.text).joined()
            TextPanel(kind: .ai, text: claim.trimmingCharacters(in: .whitespaces), title: Text("Made up"))
            TextPanel(kind: .source, text: item.payload.source.joinedText)
        case .prompt(let item):
            let p = item.payload
            if p.options.indices.contains(p.answerIndex) {
                TextPanel(kind: .prompt, text: p.options[p.answerIndex], title: Text("The better prompt"))
            }
            if let output = p.recordedOutputs?.first(where: { $0.option == p.answerIndex }) {
                TextPanel(kind: .ai, text: output.text, title: Text("What this prompt got"))
            }
        }
        Text(verbatim: puzzle.explanation)
            .font(LearnFont.body)
            .foregroundStyle(LearnColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        ForEach(puzzle.basedOn, id: \.url) { source in
            Link(destination: source.url) {
                Text("Based on: \(source.label)")
                    .font(LearnFont.footnote)
                    .multilineTextAlignment(.leading)
                    .frame(minHeight: Size.minTouchTarget, alignment: .leading)
            }
        }
    }

    /// "Caught in 14 seconds. Top 12 percent."
    private func announce() {
        let message: String
        switch outcome {
        case .caught(let timeMs, let topPercent):
            var text = String(localized: "Caught in \(timeMs / 1_000) seconds.")
            if let topPercent { text += " " + String(localized: "Top \(topPercent) percent.") }
            message = text
        case .caughtUntimed:
            message = String(localized: "Caught it.")
        case .gotAway:
            message = String(localized: "Got away this time.")
        }
        AccessibilityNotification.Announcement(message).post()
    }
}

/// Share (a timed catch only) and Done, pinned to the bottom of the result.
struct DailyBugResultButtons: View {
    let number: Int
    let outcome: DailyBugOutcome
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: Spacing.xs) {
            if case .caught(let timeMs, let topPercent) = outcome {
                DailyCatchShareButton(number: number, timeMs: timeMs, topPercent: topPercent, style: .learnPrimary)
            }
            SecondaryButton("Done", action: onDone)
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.vertical, Spacing.xs)
        .background(LearnColor.background)
    }
}

private struct ResultPreview: View {
    let outcome: DailyBugOutcome
    var xpEarned = 0

    var body: some View {
        ScrollView {
            DailyBugResultView(
                puzzle: .hallucination(PromptingPreviewData.spotHallucination),
                outcome: outcome, isOffline: true, xpEarned: xpEarned
            )
            .padding(Spacing.screen)
        }
        .safeAreaInset(edge: .bottom) { DailyBugResultButtons(number: 18, outcome: outcome) {} }
        .background(LearnColor.background)
    }
}

#Preview("Solved") {
    ResultPreview(outcome: .caught(timeMs: 14_000, topPercent: 12), xpEarned: 20)
}

#Preview("Solved, largest type") {
    ResultPreview(outcome: .caught(timeMs: 84_000, topPercent: nil), xpEarned: 20)
        .dynamicTypeSize(.accessibility5)
}

#Preview("Archive") {
    ResultPreview(outcome: .caughtUntimed)
}

#Preview("Missed, dark, largest type") {
    ResultPreview(outcome: .gotAway)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
