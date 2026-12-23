import SwiftUI

/// Semantic color tokens (docs/11-design.md). Light and dark values live in
/// `Resources/Colors.xcassets` (final palette, issue #52). CI checks their contrast
/// with `.github/scripts/check-contrast.mjs`.
///
/// Views must use these tokens. Never use raw hex or system colors for brand surfaces.
public enum LearnColor {
    // Neutrals
    public static let background = token("background")
    public static let surface = token("surface")
    public static let surfaceElevated = token("surfaceElevated")
    public static let border = token("border")
    /// An answer the learner can pick. Has no outline until it is graded.
    public static let choice = token("choice")

    // Text (each meets 4.5:1 on background, surface, and surfaceElevated)
    public static let textPrimary = token("textPrimary")
    public static let textSecondary = token("textSecondary")
    public static let textTertiary = token("textTertiary")

    // Accent (one only) and content on top of it
    public static let accent = token("accent")
    public static let textOnAccent = token("textOnAccent")

    // The blue header of Learn. The same in light and dark, except that dark is a little deeper.
    public static let hero = token("hero")
    public static let textOnHero = token("textOnHero")
    /// The dot that marks where the learner is, and the flame, on `hero`. Never text.
    public static let heroMark = token("heroMark")

    /// Warm highlight for streak flame and celebrations. Not for UI controls.
    public static let celebration = token("celebration")

    // The dark stage pictures are drawn on. The same in light and dark mode. Content on it uses
    // the dark values of the other tokens (`.onStage()` sets that).
    public static let stage = token("stage")
    /// A box on the stage.
    public static let stagePanel = token("stagePanel")
    /// Its outline when nothing is said about it. Decoration only.
    public static let stageLine = token("stageLine")
    /// The one thing that moves or matters. A fill or a line, never text. Text on it is `stage`.
    public static let stageMark = token("stageMark")

    // Feedback. Always pair with an icon and text, never color alone.
    public static let success = token("success")
    public static let error = token("error")
    public static let warning = token("warning")

    // Code theme
    public static let codeBackground = token("codeBackground")
    public static let codeKeyword = token("codeKeyword")
    public static let codeString = token("codeString")
    public static let codeNumber = token("codeNumber")
    public static let codeComment = token("codeComment")
    public static let codeFunction = token("codeFunction")
    public static let codePunctuation = token("codePunctuation")

    private static func token(_ name: String) -> Color {
        Color(name, bundle: .module)
    }
}
