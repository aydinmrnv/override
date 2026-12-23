import SwiftUI

public extension View {
    /// Content drawn on the dark stage: the other tokens take their dark values in both modes.
    func onStage() -> some View {
        environment(\.colorScheme, .dark)
    }

    /// The dark stage as a card, for a picture on a screen that isn't dark itself.
    func stageCard() -> some View {
        onStage()
            .padding(Spacing.card)
            .frame(maxWidth: .infinity)
            .background(LearnColor.stage, in: RoundedRectangle(cornerRadius: Radius.large, style: .continuous))
    }
}
