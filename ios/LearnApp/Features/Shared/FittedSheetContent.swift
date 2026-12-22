import DesignSystem
import SwiftUI

/// Content of a short sheet that is as tall as what is in it. When that is taller than the
/// screen (largest text, small phones) the sheet fills the screen and scrolls, so nothing is
/// ever cut off.
struct FittedSheetContent<Content: View>: View {
    @ViewBuilder let content: Content

    @State private var contentHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.screen)
                .padding(.top, Spacing.lg)
                .padding(.bottom, Spacing.sm)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents(contentHeight > 0 ? [.height(contentHeight)] : [.medium])
        .presentationDragIndicator(.visible)
        .presentationBackground(LearnColor.background)
    }
}
