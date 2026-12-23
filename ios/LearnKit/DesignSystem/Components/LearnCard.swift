import SwiftUI

public extension View {
    /// The standard content card: 16pt padding, full width, surface fill, hairline border.
    ///
    /// Use it instead of a hand-written `.background`. Cards that show a state (options, chips,
    /// dashed AI output) draw their own outline.
    /// - Parameters:
    ///   - fill: `surfaceElevated` for a card that holds other cards.
    ///   - padding: Space between the content and the border.
    func learnCard(_ fill: Color = LearnColor.surface, padding: CGFloat = Spacing.card) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface(fill)
    }

    /// Only the fill and border of `learnCard`, for cards with their own padding or width.
    /// On the dark stage it is a plain `stagePanel` without a border.
    func cardSurface(_ fill: Color = LearnColor.surface) -> some View { modifier(CardSurface(fill: fill)) }
}

private struct CardSurface: ViewModifier {
    let fill: Color
    @Environment(\.isOnStage) private var isOnStage

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
        content.background(isOnStage ? LearnColor.stagePanel : fill, in: shape)
            .overlay {
                if !isOnStage { shape.strokeBorder(LearnColor.border, lineWidth: Size.borderWidth).allowsHitTesting(false) }
            }
    }
}

private struct LearnCardPreview: View {
    var body: some View {
        VStack(spacing: Spacing.sm) {
            Text(verbatim: "A standard card").learnCard()
            Text(verbatim: "An elevated card").learnCard(LearnColor.surfaceElevated)
        }
        .foregroundStyle(LearnColor.textPrimary)
        .padding(Spacing.screen)
        .background(LearnColor.background)
    }
}

#Preview("Light") { LearnCardPreview() }

#Preview("Dark") { LearnCardPreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { LearnCardPreview().dynamicTypeSize(.accessibility5) }
