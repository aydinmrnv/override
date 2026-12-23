import SwiftUI

/// A text-only button for quiet actions ("Explain differently", "Undo"), in the error color for
/// `Button(role: .destructive)`. The 44pt minimum is on the label, so the whole area takes taps,
/// not just the words.
public struct TextButtonStyle: ButtonStyle {
    private let alignment: Alignment

    /// - Parameter alignment: Where the words sit when they are smaller than the tap area.
    ///   Use `.leading` in a left-aligned column so they line up with the text around them.
    public init(alignment: Alignment = .center) {
        self.alignment = alignment
    }

    public func makeBody(configuration: Configuration) -> some View {
        TextButtonBody(configuration: configuration, alignment: alignment)
    }
}

public extension ButtonStyle where Self == TextButtonStyle {
    static var learnText: TextButtonStyle { TextButtonStyle() }
    static func learnText(alignment: Alignment) -> TextButtonStyle { TextButtonStyle(alignment: alignment) }
}

private struct TextButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let alignment: Alignment

    @Environment(\.isEnabled) private var isEnabled

    private var color: Color {
        guard isEnabled else { return LearnColor.textTertiary }
        return configuration.role == .destructive ? LearnColor.error : LearnColor.accent
    }

    var body: some View {
        configuration.label
            .font(LearnFont.callout)
            .multilineTextAlignment(alignment.horizontal == .leading ? .leading : .center)
            .foregroundStyle(color)
            .frame(minWidth: Size.minTouchTarget, minHeight: Size.minTouchTarget, alignment: alignment)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? Opacity.pressed : 1)
    }
}

private struct TextButtonPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {} label: { Text(verbatim: "Explain differently") }
            Button {} label: { Text(verbatim: "Undo") }.disabled(true)
        }
        .buttonStyle(.learnText(alignment: .leading))
        .padding(Spacing.screen)
        .background(LearnColor.background)
    }
}

#Preview("Light") { TextButtonPreview() }

#Preview("Dark") { TextButtonPreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { TextButtonPreview().dynamicTypeSize(.accessibility5) }
