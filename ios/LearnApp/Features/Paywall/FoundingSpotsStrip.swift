import DesignSystem
import Models
import SwiftUI

/// "312 of 500 founding spots left" above the paywall while the founding offer is live
/// (docs/19-screens.md S40, docs/00-decisions.md Website stats).
struct FoundingSpotsStrip: View {
    let spots: FoundingSpots

    var body: some View {
        Label {
            Text("\(spots.shownRemaining) of \(spots.total) founding spots left")
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textPrimary)
        } icon: {
            Image(systemName: "sparkles")
                .foregroundStyle(LearnColor.accent)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.sm)
        .padding(.horizontal, Spacing.screen)
        .background(LearnColor.surface)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Light") {
    FoundingSpotsStrip(spots: FoundingSpots(total: 500, remaining: 312, live: true))
}

#Preview("Dark") {
    FoundingSpotsStrip(spots: FoundingSpots(total: 500, remaining: 7, live: true))
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    FoundingSpotsStrip(spots: FoundingSpots(total: 500, remaining: 312, live: true))
        .dynamicTypeSize(.accessibility5)
}
