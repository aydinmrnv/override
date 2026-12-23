import SwiftUI

public extension EnvironmentValues {
    /// Inside the dark stage, where a card is a plain `stagePanel` fill without an outline.
    @Entry var isOnStage = false
}

public extension View {
    /// Content drawn on the dark stage: the other tokens take their dark values in both modes.
    func onStage() -> some View {
        environment(\.colorScheme, .dark).environment(\.isOnStage, true)
    }

    /// The dark stage across the whole width. It reaches above the top of the screen, so pulling
    /// the page down shows no gap under the lesson's header.
    func stageArea() -> some View {
        onStage()
            .frame(maxWidth: .infinity)
            .background { LearnColor.stage.padding(.top, -Size.heroOverscroll) }
    }

    /// The dark stage as a card, for a picture on a page that isn't dark itself (previews of lesson
    /// pictures). A lesson draws its pictures straight on `stageArea()`.
    func stageCard() -> some View {
        onStage()
            .padding(Spacing.card)
            .frame(maxWidth: .infinity)
            .background(LearnColor.stage, in: RoundedRectangle(cornerRadius: Radius.large, style: .continuous))
    }
}
