import DesignSystem
import SwiftUI

extension View {
    /// Makes a medium sheet work at accessibility text sizes: it opens large, keeps `button`
    /// pinned to the bottom, and scrolls below the drag indicator. At other sizes the sheet
    /// opens at medium and the caller shows the button in its content.
    /// Apply it to the sheet's `ScrollView`.
    func largeTextSheet<Pinned: View>(@ViewBuilder button: () -> Pinned) -> some View {
        modifier(LargeTextSheet(button: button()))
    }
}

private struct LargeTextSheet<Pinned: View>: ViewModifier {
    let button: Pinned

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        let isLargeText = dynamicTypeSize.isAccessibilitySize
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if isLargeText {
                    button
                        .padding(.horizontal, Spacing.screen)
                        .padding(.vertical, Spacing.xs)
                        .background(LearnColor.background)
                }
            }
            // Padding outside the scroll view, so scrolled text never runs under the indicator.
            .padding(.top, isLargeText ? Spacing.md : 0)
            .presentationDetents(isLargeText ? [.large] : [.medium, .large])
            .presentationDragIndicator(.visible)
    }
}
