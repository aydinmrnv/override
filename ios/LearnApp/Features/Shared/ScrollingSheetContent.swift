import DesignSystem
import SwiftUI

/// Content of a sheet that scrolls when it is taller than the screen (largest text, small
/// phones), so nothing is ever cut off.
struct ScrollingSheetContent<Content: View>: View {
    /// iOS draws a sheet that is not full height at 96% of its size, text included, so use a
    /// shorter detent only where docs/19-screens.md asks for one.
    var detents: Set<PresentationDetent> = [.large]
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.screen)
                .padding(.top, Spacing.lg)
                .padding(.bottom, Spacing.sm)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents(detents)
        .presentationDragIndicator(.visible)
        .presentationBackground(LearnColor.background)
    }
}
