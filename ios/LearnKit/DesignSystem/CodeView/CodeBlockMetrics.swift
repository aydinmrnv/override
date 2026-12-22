import SwiftUI

/// Layout tokens specific to `CodeBlock` (docs/11-design.md, Code presentation).
public enum CodeBlockMetrics {
    /// Vertical padding per code row. With SF Mono at `.body` this gives a line height near 1.4.
    public static let rowVerticalPadding: CGFloat = Spacing.xxs
    /// Gap between the line number gutter and the code.
    public static let gutterSpacing: CGFloat = Spacing.sm
    /// Width of the trailing fade that hints at horizontal scrolling.
    public static let fadeEdgeWidth: CGFloat = Spacing.md
    /// Width of the column that holds the highlight icon (scales with Dynamic Type).
    public static let markerColumnWidth: CGFloat = Spacing.md
    /// Outline width of a selected line.
    public static let selectionBorderWidth: CGFloat = 2
    /// Fill opacity for selected and highlighted rows.
    public static let rowTintOpacity: Double = 0.14
    /// Dash pattern for an empty blank slot.
    public static let emptyBlankDash: [CGFloat] = [Spacing.xxs, Spacing.xxs / 2]
    /// Code stops growing here (about twice the default size). Prompts and answers keep scaling.
    public static let largestTextSize = DynamicTypeSize.accessibility2
    /// Minimum horizontal overflow (points) before the fade hint shows.
    public static let overflowThreshold: CGFloat = 1
}

/// The haptics toggle shared with the app's `Haptics` service, so DesignSystem
/// components that play feedback (CodeBlock's selection tick) respect the same setting.
public enum HapticsPreference {
    /// `@AppStorage` key. Must match `Haptics.enabledKey` in the app (covered by a test).
    public static let enabledKey = "settings.hapticsEnabled"
    public static let enabledByDefault = true
}
