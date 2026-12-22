import DesignSystem
import SwiftUI

extension View {
    /// The look of a result banner (docs/19-screens.md, S15): a raised, full width panel with a
    /// rule on top in the result's color. Shared by lessons and the first puzzle. Without a `tint`
    /// it is the plain page background.
    func resultBannerSurface(tint: Color?) -> some View {
        background(tint == nil ? LearnColor.background : LearnColor.surfaceElevated)
            .overlay(alignment: .top) {
                if let tint {
                    Rectangle().fill(tint).frame(height: OptionCardMetrics.emphasisBorderWidth)
                }
            }
    }
}
