import DesignSystem
import SwiftUI

/// Content of a sheet that scrolls when it is taller than the screen (largest text, small
/// phones), so nothing is ever cut off.
struct ScrollingSheetContent<Content: View>: View {
    /// Opens at half height and can be pulled up, for sheets docs/19-screens.md calls medium.
    /// Full height at accessibility text sizes. iOS draws a sheet that is not full height at 96%
    /// of its size, text included, so the accessibility audit only passes at full height.
    var opensAtHalfHeight = false
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Once at full height for large text, the sheet stays there if the text size changes while
    /// it is open. The accessibility audit changes it, and measured the text at 96% before.
    @State private var staysAtFullHeight = false

    private var detents: Set<PresentationDetent> {
        let isFullHeight = !opensAtHalfHeight || dynamicTypeSize.isAccessibilitySize || staysAtFullHeight
        return isFullHeight ? [.large] : [.medium, .large]
    }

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
        .onChange(of: dynamicTypeSize.isAccessibilitySize, initial: true) { _, isLargeText in
            if isLargeText { staysAtFullHeight = true }
        }
        .presentationDragIndicator(.visible)
        .presentationBackground(LearnColor.background)
    }
}
