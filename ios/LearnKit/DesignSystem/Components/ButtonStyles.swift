import SwiftUI

/// Filled accent button: the one primary action on a screen (Check, Continue).
/// A `Button(role: .destructive)` gets the error fill instead, for actions that can't be undone.
public struct PrimaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        StyledButtonBody(
            configuration: configuration,
            prominence: configuration.role == .destructive ? .destructive : .primary
        )
    }
}

/// Outlined button for secondary actions.
public struct SecondaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        StyledButtonBody(configuration: configuration, prominence: .secondary)
    }
}

public extension ButtonStyle where Self == PrimaryButtonStyle {
    static var learnPrimary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

public extension ButtonStyle where Self == SecondaryButtonStyle {
    static var learnSecondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

private struct StyledButtonBody: View {
    enum Prominence { case primary, destructive, secondary }

    let configuration: ButtonStyleConfiguration
    let prominence: Prominence

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
    }

    // Disabled buttons swap colors instead of fading, so the label stays readable
    // (4.5:1, checked by `.github/scripts/check-contrast.mjs`).
    private var labelColor: Color {
        guard isEnabled else { return LearnColor.textTertiary }
        return prominence == .secondary ? LearnColor.accent : LearnColor.textOnAccent
    }

    private var fill: Color {
        guard isEnabled else { return LearnColor.surfaceElevated }
        return switch prominence {
        case .primary: LearnColor.accent
        case .destructive: LearnColor.error
        case .secondary: LearnColor.surface
        }
    }

    var body: some View {
        configuration.label
            .font(LearnFont.button)
            .multilineTextAlignment(.center)
            .foregroundStyle(labelColor)
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.xs)
            .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget)
            .background(fill, in: shape)
            .overlay {
                if prominence == .secondary || !isEnabled {
                    shape.strokeBorder(LearnColor.border, lineWidth: Size.borderWidth)
                }
            }
            .contentShape(shape)
            .opacity(isEnabled && configuration.isPressed ? Opacity.pressed : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? Motion.pressedScale : 1)
            .animation(.spring(duration: Motion.quick), value: configuration.isPressed)
    }
}
