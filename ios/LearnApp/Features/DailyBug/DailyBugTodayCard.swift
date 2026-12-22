import Brand
import DesignSystem
import Models
import SwiftUI

/// The today card on the Daily tab (docs/19-screens.md, S34): unsolved, solved, or missed.
struct DailyBugTodayCard: View {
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
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(verbatim: "\(Brand.dailyPuzzleName) #\(slot.number)")
                .font(LearnFont.title)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let result {
                played(result)
            } else {
                unplayed
            }
        }
        .padding(Spacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.large, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var unplayed: some View {
        Text(slot.day.date, format: .dateTime.weekday(.wide).month(.wide).day())
            .font(LearnFont.footnote)
            .foregroundStyle(LearnColor.textSecondary)
        Group {
            switch slot.kind {
            case .hallucination: Text("Spot what the AI made up")
            case .prompt: Text("Pick the prompt that wins")
            }
        }
        .font(LearnFont.headline)
        .foregroundStyle(LearnColor.textPrimary)
        Text("Everyone gets the same one. How fast can you catch it?")
            .font(LearnFont.body)
            .foregroundStyle(LearnColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        PrimaryButton(isStarted ? "Keep playing" : "Start", action: onStart)
        Text(isStarted ? "Your time keeps running." : "The clock starts when the puzzle appears.")
            .font(LearnFont.footnote)
            .foregroundStyle(LearnColor.textSecondary)
    }

    @ViewBuilder
    private func played(_ result: DailyCatchResult) -> some View {
        if result.solved, let timeMs = result.timeMs {
            Text("Caught in \(DailyCatchFormat.time(ms: timeMs))")
                .font(LearnFont.largeTitle)
                .foregroundStyle(LearnColor.textPrimary)
            if let pct = result.topPercent {
                Text("Top \(pct)%")
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
            } else {
                Text(isOffline ? "We'll rank you when you're back online." : "Calculating...")
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.textSecondary)
            }
            DailyCatchShareButton(number: result.number, timeMs: timeMs, topPercent: result.topPercent, style: .learnSecondary)
        } else {
            Text("Today's one got away.")
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
        }
        SecondaryButton("See the answer", action: onReview)
        countdown
    }

    /// "Next one in 8h 22m", refreshed each minute and not announced.
    private var countdown: some View {
        TimelineView(.everyMinute) { context in
            let minutes = max(0, Int(nextPuzzle.timeIntervalSince(context.date) / 60))
            Text("Next one in \(DailyCatchFormat.countdown(minutes: minutes))")
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textSecondary)
                .monospacedDigit()
                .accessibilityLabel(Text("Next one in \(DailyCatchFormat.countdown(minutes: minutes, width: .wide))"))
        }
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
    DailyBugTodayCard(slot: previewSlot, result: nil, isOffline: false, nextPuzzle: .now.addingTimeInterval(3_600)) {}
        .padding(Spacing.screen)
        .background(LearnColor.background)
}

#Preview("Started") {
    DailyBugTodayCard(slot: previewSlot, result: nil, isOffline: false, nextPuzzle: .now.addingTimeInterval(3_600), isStarted: true) {}
        .padding(Spacing.screen)
        .background(LearnColor.background)
}

#Preview("Solved, dark") {
    DailyBugTodayCard(
        slot: previewSlot,
        result: DailyCatchResult(day: previewSlot.day, number: 18, kind: .hallucination, solved: true, timeMs: 14_000, topPercent: 12),
        isOffline: false,
        nextPuzzle: .now.addingTimeInterval(20_000)
    ) {}
    .padding(Spacing.screen)
    .background(LearnColor.background)
    .preferredColorScheme(.dark)
}

#Preview("Missed, largest type") {
    DailyBugTodayCard(
        slot: previewSlot,
        result: DailyCatchResult(day: previewSlot.day, number: 18, kind: .hallucination, solved: false, timeMs: nil),
        isOffline: true,
        nextPuzzle: .now.addingTimeInterval(20_000)
    ) {}
    .padding(Spacing.screen)
    .background(LearnColor.background)
    .dynamicTypeSize(.accessibility5)
}
