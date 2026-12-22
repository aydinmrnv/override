import DesignSystem
import SwiftUI

/// Out of hearts (docs/19-screens.md, S42). Medium sheet shown when the last heart is lost
/// (on Continue) or when Start is tapped with 0 hearts.
///
/// Offers unlimited hearts (paywall, trigger `hearts`), waiting (live countdown), and
/// practice without hearts. After a purchase the main button becomes "Keep going".
struct OutOfHeartsSheet: View {
    enum Context: Hashable {
        /// Opened mid-lesson. The close button ends the lesson.
        case lesson
        /// Opened from the path. The close button only closes the sheet.
        case path
    }

    let context: Context
    /// When the next heart comes back. `nil` means a heart is already back.
    let nextRefill: Date?
    /// Shows "Practice without hearts" (only when a completed lesson exists).
    let canPractice: Bool
    let onKeepGoing: () -> Void
    let onPractice: () -> Void
    let onClose: () -> Void

    /// Optional so previews and tests can show the sheet without purchases.
    @Environment(PurchaseService.self) private var purchases: PurchaseService?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showsPaywall = false

    private var isPaid: Bool { purchases?.isPaid ?? false }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            content(remaining: nextRefill.map { max(0, $0.timeIntervalSince(timeline.date)) } ?? 0)
        }
        .background(LearnColor.background)
        .fullScreenCover(isPresented: $showsPaywall) {
            PaywallScreen(trigger: .hearts)
        }
    }

    private func content(remaining: TimeInterval) -> some View {
        // A purchase makes hearts unlimited, so the learner can carry on right away.
        let heartIsBack = remaining <= 0 || isPaid
        return ScrollView {
            VStack(spacing: Spacing.md) {
                VStack(spacing: Spacing.xs) {
                    Image(systemName: heartIsBack ? "heart.fill" : "heart.slash")
                        .font(LearnFont.largeTitle)
                        .foregroundStyle(heartIsBack ? LearnColor.error : LearnColor.textTertiary)
                        .accessibilityHidden(true)
                    Group {
                        if isPaid {
                            Text("Unlimited hearts")
                        } else if heartIsBack {
                            Text("A heart is back.")
                        } else {
                            Text("Out of hearts")
                        }
                    }
                    .font(LearnFont.title)
                    .foregroundStyle(LearnColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    if !heartIsBack {
                        countdown(remaining: remaining)
                    }
                }
                .multilineTextAlignment(.center)

                if !dynamicTypeSize.isAccessibilitySize { mainButton(heartIsBack: heartIsBack) }
                if canPractice {
                    VStack(spacing: Spacing.xs) {
                        SecondaryButton("Practice without hearts", action: onPractice)
                        Text("Replay a lesson you've finished. Half XP, no hearts needed. It still counts for your streak.")
                            .font(LearnFont.footnote)
                            .foregroundStyle(LearnColor.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                }
                Button(action: onClose) {
                    closeTitle
                        .font(LearnFont.button)
                        .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(LearnColor.accent)
            }
            .padding(Spacing.screen)
        }
        .largeTextSheet { mainButton(heartIsBack: heartIsBack) }
    }

    /// Pinned to the bottom at accessibility text sizes.
    @ViewBuilder
    private func mainButton(heartIsBack: Bool) -> some View {
        if heartIsBack {
            PrimaryButton("Keep going", action: onKeepGoing)
        } else if purchases != nil {
            PrimaryButton("Get unlimited hearts") { showsPaywall = true }
        }
    }

    /// The countdown ticks every second on screen. VoiceOver gets a label rounded to the
    /// minute, so it only changes once a minute (S42 A11y).
    private func countdown(remaining: TimeInterval) -> some View {
        Text("Next heart in \(HeartsCountdown.clock(remaining)).")
            .font(LearnFont.body)
            .monospacedDigit()
            .foregroundStyle(LearnColor.textSecondary)
            .accessibilityLabel(Text("Next heart in \(HeartsCountdown.spoken(remaining))."))
    }

    private var closeTitle: Text {
        switch context {
        case .lesson: Text("End lesson")
        case .path: Text("Close")
        }
    }
}

/// Formats the time until the next heart.
enum HeartsCountdown {
    /// "12:05" under an hour, "3:12:05" from one hour up. Seconds round up so the clock
    /// never shows 0:00 while a heart is still on its way.
    static func clock(_ remaining: TimeInterval) -> String {
        let seconds = Int(max(0, remaining).rounded(.up))
        let pattern: Duration.TimeFormatStyle.Pattern = seconds >= 3600
            ? .hourMinuteSecond
            : .minuteSecond
        return Duration.seconds(seconds).formatted(.time(pattern: pattern))
    }

    /// "3 hours, 12 minutes" for VoiceOver, rounded up to the minute.
    static func spoken(_ remaining: TimeInterval) -> String {
        let minutes = Int((max(0, remaining) / 60).rounded(.up))
        return Duration.seconds(max(1, minutes) * 60)
            .formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }
}

#Preview("Light") {
    Color.clear.sheet(isPresented: .constant(true)) {
        OutOfHeartsSheet(
            context: .lesson,
            nextRefill: .now.addingTimeInterval(3 * 60 * 60 + 125),
            canPractice: true,
            onKeepGoing: {},
            onPractice: {},
            onClose: {}
        )
    }
}

#Preview("Dark, heart back") {
    Color.clear.sheet(isPresented: .constant(true)) {
        OutOfHeartsSheet(context: .path, nextRefill: nil, canPractice: false, onKeepGoing: {}, onPractice: {}, onClose: {})
    }
    .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    Color.clear.sheet(isPresented: .constant(true)) {
        OutOfHeartsSheet(
            context: .lesson,
            nextRefill: .now.addingTimeInterval(605),
            canPractice: true,
            onKeepGoing: {},
            onPractice: {},
            onClose: {}
        )
    }
    .dynamicTypeSize(.accessibility5)
}
