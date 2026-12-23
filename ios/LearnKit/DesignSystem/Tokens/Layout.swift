import CoreGraphics

/// Spacing on an 8pt grid (docs/11-design.md). `xxs` is the half step for tight pairs
/// like an icon next to its label.
public enum Spacing {
    public static let grid: CGFloat = 8

    public static let xxs: CGFloat = grid / 2   // 4
    public static let xs: CGFloat = grid         // 8
    public static let sm: CGFloat = grid * 2     // 16
    public static let md: CGFloat = grid * 3     // 24
    public static let lg: CGFloat = grid * 4     // 32
    public static let xl: CGFloat = grid * 6     // 48

    /// Horizontal padding for screen content.
    public static let screen: CGFloat = 20
    /// Inner padding for cards.
    public static let card: CGFloat = grid * 2   // 16
}

/// Corner radius tokens. Use with `.continuous` corner style.
public enum Radius {
    public static let small: CGFloat = 8
    public static let medium: CGFloat = 14
    public static let large: CGFloat = 22
}

/// Fixed sizes.
public enum Size {
    /// Minimum touch target (Apple HIG).
    public static let minTouchTarget: CGFloat = 44
    /// Hairline borders on cards and secondary buttons.
    public static let borderWidth: CGFloat = 1
    /// The system Sign in with Apple button at the default text size, and the tallest it grows.
    public static let appleButtonHeight: CGFloat = 50
    public static let appleButtonMaxHeight: CGFloat = 100
    /// The mark of a lesson on the path, and the largest it grows to at large text sizes.
    public static let pathNode: CGFloat = 34
    public static let pathNodeMax: CGFloat = 60
    /// Thickness of a path mark's ring, and of the line between two marks.
    public static let pathRing: CGFloat = 4
    public static let pathLine: CGFloat = 3
    /// The unit's progress ring on Learn, and a small one in a unit's header.
    public static let unitRing: CGFloat = 116
    public static let unitRingLine: CGFloat = 13
    /// The ring of a reward screen is thinner, so a checkpoint's questions fit as parts.
    public static let rewardRingLine: CGFloat = 8
    public static let smallRing: CGFloat = 36
    public static let smallRingLine: CGFloat = 5
    /// How far the blue header of Learn and the lesson's dark stage reach above the screen, for pulling down.
    public static let heroOverscroll: CGFloat = 1000
    /// The lesson's progress bar.
    public static let progressBar: CGFloat = 7
    /// Width of a popover card, such as the lesson start card. Fits the smallest iPhone.
    public static let popoverWidth: CGFloat = 280
    /// The space a popover on the path needs below its node, at the default text size.
    public static let popoverRoom: CGFloat = 170
    /// Smallest height of a text editor for a typed answer or prompt (about 4 lines).
    public static let textEditorMinHeight: CGFloat = 120
}

/// Opacity tokens.
public enum Opacity {
    public static let disabled: Double = 0.4
    /// The unfinished part of a progress ring.
    public static let track: Double = 0.3
    /// The step on screen in a lesson's progress bar.
    public static let current: Double = 0.65
    /// A quiet tile behind a symbol.
    public static let tint: Double = 0.15
    public static let pressed: Double = 0.85
}

/// Motion tokens. Always gate on Reduce Motion where movement is involved.
public enum Motion {
    /// Scale applied to buttons while pressed (skipped under Reduce Motion).
    public static let pressedScale: CGFloat = 0.97
    /// Short spring duration for press and state changes.
    public static let quick: Double = 0.2
    /// How long a wrong answer shakes.
    public static let shake: Double = 0.4
    /// The current path node's ring: how far it grows and one breath in seconds.
    public static let pulseScale: CGFloat = 1.08
    public static let pulse: Double = 1.2
    /// A path node filling in after its lesson, and how much it bounces.
    public static let advance: Double = 0.5
    public static let advanceBounce: Double = 0.35
    /// The ring that spreads from a finished node: how far it grows.
    public static let rippleScale: CGFloat = 1.6
    /// How long to let a screen change and its scrolling finish before opening something on it.
    public static let settle: Double = 0.6
}
