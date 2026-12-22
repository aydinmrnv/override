import SwiftUI

extension View {
    /// A solid bar at the top or bottom of scrolling content. Content fades out just before the
    /// bar instead of being cut mid line, and never shows behind its controls.
    public func softEdgeBar(_ edge: VerticalEdge) -> some View {
        modifier(SoftEdgeBar(edge: edge))
    }
}

private struct SoftEdgeBar: ViewModifier {
    let edge: VerticalEdge

    /// No taller than the content's own padding, so content at rest is not faded.
    private static let fadeHeight = Spacing.sm

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity)
            .background(LearnColor.background)
            .overlay(alignment: edge == .top ? .bottom : .top) {
                LinearGradient(
                    colors: [LearnColor.background, LearnColor.background.opacity(0)],
                    startPoint: edge == .top ? .top : .bottom,
                    endPoint: edge == .top ? .bottom : .top
                )
                .frame(height: Self.fadeHeight)
                .offset(y: edge == .top ? Self.fadeHeight : -Self.fadeHeight)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
    }
}

#Preview {
    ScrollView {
        Text(verbatim: String(repeating: "Lesson text that scrolls under both bars. ", count: 60))
            .font(LearnFont.body)
            .foregroundStyle(LearnColor.textPrimary)
            .padding(Spacing.screen)
    }
    .background(LearnColor.background)
    .safeAreaInset(edge: .top, spacing: 0) {
        StatPill(.hearts, value: 5, accessibilityLabel: Text(verbatim: "5 hearts")).softEdgeBar(.top)
    }
    .safeAreaInset(edge: .bottom) {
        PrimaryButton("Check") {}.padding(Spacing.screen).softEdgeBar(.bottom)
    }
}
