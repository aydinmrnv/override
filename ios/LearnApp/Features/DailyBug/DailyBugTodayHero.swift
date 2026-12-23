import DesignSystem
import Models
import SwiftUI

/// Today's puzzle on the Daily tab (docs/19-screens.md, S34), on the blue field: unsolved, solved,
/// or missed. The navigation bar above it has the name and number.
struct DailyBugTodayHero: View {
    let slot: DailyCatchSlot
    let result: DailyCatchResult?
    let isOffline: Bool
    let nextPuzzle: Date
    /// The learner opened today's puzzle and left: its clock is still running.
    var isStarted = false
    let onStart: () -> Void
    /// Opens today's answer and explanation again.
    var onReview: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            if let result {
                played(result)
            } else {
                unplayed
            }
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.top, Spacing.xs)
        .padding(.bottom, Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .heroArea()
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var unplayed: some View {
        Group {
            switch slot.kind {
            case .hallucination: title(Text("Spot what the AI made up"))
            case .prompt: title(Text("Pick the prompt that wins"))
            }
        }
        Button(action: onStart) {
            // The clock is no surprise: it starts, or keeps running, when the puzzle opens.
            HeroButtonLabel(
                title: isStarted ? Text("Keep playing") : Text("Start"),
                detail: isStarted ? Text("Your time keeps running.") : Text("Against the clock"),
                systemImage: isStarted ? "stopwatch" : "play.fill"
            )
        }
        .buttonStyle(HeroButtonStyle())
    }

    @ViewBuilder
    private func played(_ result: DailyCatchResult) -> some View {
        if result.solved, let timeMs = result.timeMs {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                title(Text("Caught in \(DailyCatchFormat.time(ms: timeMs))"))
                rank(result)
            }
            DailyCatchShareButton(number: result.number, timeMs: timeMs, topPercent: result.topPercent, style: HeroButtonStyle())
            answerButton(isFilled: false)
        } else {
            title(Text("Today's one got away."))
            answerButton(isFilled: true)
        }
        countdown
    }

    private func title(_ text: Text) -> some View {
        text
            .font(LearnFont.display)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func rank(_ result: DailyCatchResult) -> some View {
        Group {
            if let pct = result.topPercent {
                Text("Top \(pct)%")
            } else {
                Text(isOffline ? "We'll rank you when you're back online." : "Calculating...")
            }
        }
        .font(LearnFont.headline)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func answerButton(isFilled: Bool) -> some View {
        Button(action: onReview) {
            Text("See the answer")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(HeroButtonStyle(isFilled: isFilled))
    }

    /// "Next one in 8h 22m", refreshed each minute and not announced.
    private var countdown: some View {
        TimelineView(.everyMinute) { context in
            let minutes = max(0, Int(nextPuzzle.timeIntervalSince(context.date) / 60))
            Text("Next one in \(DailyCatchFormat.countdown(minutes: minutes))")
                .font(LearnFont.callout)
                .monospacedDigit()
                .accessibilityLabel(Text("Next one in \(DailyCatchFormat.countdown(minutes: minutes, width: .wide))"))
        }
    }
}

/// The same field when today's puzzle is missing.
struct DailyBugMissingHero: View {
    let retry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Today's puzzle didn't load.")
                .font(LearnFont.display)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Button(action: retry) {
                HeroButtonLabel(title: Text("Try again"), systemImage: "arrow.clockwise")
            }
            .buttonStyle(HeroButtonStyle())
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.top, Spacing.xs)
        .padding(.bottom, Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .heroArea()
    }
}

extension LocalDay {
    /// Noon on this day in the current time zone, for display only.
    var date: Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? .now
    }
}

private let previewSlot = DailyCatchSlot(day: LocalDay(year: 2026, month: 12, day: 18), number: 18, kind: .hallucination, itemId: "x")

#Preview("Unsolved") {
    DailyBugTodayHero(slot: previewSlot, result: nil, isOffline: false, nextPuzzle: .now.addingTimeInterval(3_600)) {}
        .frame(maxHeight: .infinity, alignment: .top)
        .background(LearnColor.background)
}

#Preview("Started") {
    DailyBugTodayHero(slot: previewSlot, result: nil, isOffline: false, nextPuzzle: .now.addingTimeInterval(3_600), isStarted: true) {}
        .frame(maxHeight: .infinity, alignment: .top)
        .background(LearnColor.background)
}

#Preview("Solved, dark") {
    DailyBugTodayHero(
        slot: previewSlot,
        result: DailyCatchResult(day: previewSlot.day, number: 18, kind: .hallucination, solved: true, timeMs: 14_000, topPercent: 12),
        isOffline: false,
        nextPuzzle: .now.addingTimeInterval(20_000)
    ) {}
    .frame(maxHeight: .infinity, alignment: .top)
    .background(LearnColor.background)
    .preferredColorScheme(.dark)
}

#Preview("Missed, largest type") {
    DailyBugTodayHero(
        slot: previewSlot,
        result: DailyCatchResult(day: previewSlot.day, number: 18, kind: .hallucination, solved: false, timeMs: nil),
        isOffline: true,
        nextPuzzle: .now.addingTimeInterval(20_000)
    ) {}
    .frame(maxHeight: .infinity, alignment: .top)
    .background(LearnColor.background)
    .dynamicTypeSize(.accessibility5)
}

#Preview("Didn't load") {
    DailyBugMissingHero {}
        .frame(maxHeight: .infinity, alignment: .top)
        .background(LearnColor.background)
}
