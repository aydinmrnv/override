import DesignSystem
import Models
import SwiftUI

/// Hearts details from the hearts pill (docs/19-screens.md, S11): how many are left, when the
/// next one comes back, and the ways to keep learning without waiting.
struct HeartsSheet: View {
    /// "Practice without hearts", or `nil` when no lesson is completed yet.
    let onPractice: (() -> Void)?
    let onClose: () -> Void

    @Environment(HeartsStore.self) private var heartsStore: HeartsStore?
    /// Optional so previews and tests can show the sheet without purchases.
    @Environment(PurchaseService.self) private var purchases: PurchaseService?
    @State private var showsPaywall = false
    @ScaledMetric(relativeTo: .title) private var heartSize = Spacing.lg

    private var isUnlimited: Bool { heartsStore?.hasUnlimitedHearts == true }

    var body: some View {
        ScrollingSheetContent(opensAtHalfHeight: true) {
            VStack(spacing: Spacing.md) {
                if isUnlimited {
                    unlimited
                } else {
                    // Ticks for the countdown, and so a heart that comes back shows up.
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        let hearts = heartsStore?.available ?? Hearts.maximum
                        status(hearts: hearts)
                            // Stores the heart that came back, so the pill behind shows it too.
                            .onChange(of: hearts) { heartsStore?.refresh() }
                    }
                    if purchases != nil {
                        PrimaryButton("Get unlimited hearts") { showsPaywall = true }
                    }
                    if let onPractice {
                        SecondaryButton("Practice without hearts", action: onPractice)
                    }
                }
                Button("Close", action: onClose)
                    .buttonStyle(.learnText)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
        .fullScreenCover(isPresented: $showsPaywall) {
            PaywallScreen(trigger: .hearts)
        }
    }

    private var unlimited: some View {
        VStack(spacing: Spacing.xs) {
            Image(systemName: "infinity")
                .font(LearnFont.largeTitle)
                .foregroundStyle(LearnColor.error)
                .accessibilityHidden(true)
            Text("Unlimited hearts. Mistakes are free.")
                .font(LearnFont.title)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private func status(hearts: Int) -> some View {
        VStack(spacing: Spacing.xs) {
            HStack(spacing: Spacing.xxs) {
                ForEach(0..<Hearts.maximum, id: \.self) { index in
                    // Grows with the text size until the row is full.
                    Image(systemName: index < hearts ? "heart.fill" : "heart")
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: heartSize)
                        .foregroundStyle(index < hearts ? LearnColor.error : LearnColor.textTertiary)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(hearts) hearts"))
            if let refill = heartsStore?.nextRefill {
                let remaining = max(0, refill.timeIntervalSinceNow)
                Text("Next heart in \(HeartsCountdown.clock(remaining)).")
                    .font(LearnFont.title)
                    .monospacedDigit()
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(Text("Next heart in \(HeartsCountdown.spoken(remaining))."))
                    .accessibilityAddTraits(.isHeader)
            } else {
                Text("All \(Hearts.maximum) hearts ready.")
                    .font(LearnFont.title)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            Text("You lose a heart for each wrong answer. One comes back every 4 hours.")
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#Preview("Light") {
    HeartsSheet(onPractice: {}, onClose: {})
        .environment(HeartsStore(defaults: UserDefaults()))
}

#Preview("Dark, paid") {
    HeartsSheet(onPractice: nil, onClose: {})
        .environment(HeartsStore(defaults: UserDefaults(), hasUnlimitedHearts: true))
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    HeartsSheet(onPractice: {}, onClose: {})
        .environment(HeartsStore(defaults: UserDefaults()))
        .dynamicTypeSize(.accessibility5)
}
