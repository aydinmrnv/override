import SwiftUI

/// A tappable answer card (docs/11-design.md): Predict the Output, Multiple Choice,
/// diagnose and fix steps, verdicts.
///
/// The card only shows state. Whether an option is correct is decided by grading in
/// LearnKit, never here. Result states always pair a tint with an icon, never color alone.
public struct OptionCard: View {
    public enum Status: Hashable, Sendable {
        /// Not chosen.
        case idle
        /// Chosen, not checked yet (accent fill).
        case selected
        /// The correct answer, after checking (success tint and checkmark).
        case correct
        /// The learner's wrong choice, after checking (error tint, xmark, and one short shake).
        case incorrect
    }

    public enum Style: Sendable {
        /// Plain text, in the body font.
        case text
        /// Code or program output, in SF Mono. Multi-line text keeps its line breaks.
        case code
    }

    private let text: String
    private let marker: String?
    private let status: Status
    private let style: Style
    private let trailingImage: String?
    private let accessibilityLabel: Text?
    private let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// - Parameters:
    ///   - text: The option, shown verbatim (content text, not a catalog key).
    ///   - marker: A short leading marker, such as "A".
    ///   - status: Display state.
    ///   - style: `.code` for code or output.
    ///   - trailingImage: A symbol at the end, where the result icon goes after checking.
    ///   - accessibilityLabel: Spoken label. Defaults to the text.
    public init(
        _ text: String,
        marker: String? = nil,
        status: Status = .idle,
        style: Style = .text,
        trailingImage: String? = nil,
        accessibilityLabel: Text? = nil,
        action: @escaping () -> Void
    ) {
        self.text = text
        self.marker = marker
        self.status = status
        self.style = style
        self.trailingImage = trailingImage
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                if let marker {
                    Text(verbatim: marker)
                        .font(LearnFont.headline)
                        .foregroundStyle(status == .selected ? LearnColor.textOnAccent : LearnColor.textSecondary)
                }
                Text(verbatim: text)
                    .font(style == .code ? LearnFont.code : LearnFont.body)
                    .foregroundStyle(status == .selected ? LearnColor.textOnAccent : LearnColor.textPrimary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(LearnFont.headline)
                        .foregroundStyle(iconColor)
                }
            }
            .padding(Spacing.card)
            .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget, alignment: .leading)
            .choiceSurface(status)
        }
        .buttonStyle(OptionCardButtonStyle(reduceMotion: reduceMotion))
        .animation(reduceMotion ? nil : .spring(duration: Motion.quick), value: status)
        .shake(whenWrong: status == .incorrect)
        .accessibilityLabel(accessibilityLabel ?? Text(verbatim: text))
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(status == .selected ? .isSelected : [])
    }

    private var systemImage: String? {
        switch status {
        case .idle, .selected: trailingImage
        case .correct: "checkmark.circle.fill"
        case .incorrect: "xmark.circle.fill"
        }
    }

    private var iconColor: Color {
        switch status {
        case .idle: LearnColor.textSecondary
        case .selected: LearnColor.textOnAccent
        case .correct, .incorrect: status.tint
        }
    }

    private var accessibilityValue: String {
        switch status {
        case .idle, .selected: ""
        case .correct:
            String(localized: "Correct answer", bundle: .module, comment: "VoiceOver state of the correct option after checking.")
        case .incorrect:
            String(localized: "Your answer, incorrect", bundle: .module, comment: "VoiceOver state of the learner's wrong option after checking.")
        }
    }
}

private extension OptionCard.Status {
    var tint: Color {
        switch self {
        case .idle: LearnColor.choice
        case .selected: LearnColor.accent
        case .correct: LearnColor.success
        case .incorrect: LearnColor.error
        }
    }
}

public extension View {
    /// The look of everything the learner can pick: a filled block without an outline, solid blue
    /// once picked, and a tint with an outline after checking. Text on a picked one is `textOnAccent`.
    func choiceSurface(_ status: OptionCard.Status) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.large, style: .continuous)
        let isGraded = status == .correct || status == .incorrect
        return background(isGraded ? status.tint.opacity(OptionCardMetrics.tintOpacity) : status.tint, in: shape)
            .overlay { if isGraded { shape.strokeBorder(status.tint, lineWidth: OptionCardMetrics.emphasisBorderWidth) } }
            .contentShape(shape)
    }
}

/// Layout tokens for `OptionCard`.
public enum OptionCardMetrics {
    /// Fill opacity for result states.
    public static let tintOpacity: Double = 0.14
    /// Outline width for result states.
    public static let emphasisBorderWidth: CGFloat = 2
}

private struct OptionCardButtonStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? Opacity.pressed : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? Motion.pressedScale : 1)
            .animation(.spring(duration: Motion.quick), value: configuration.isPressed)
    }
}

private struct OptionCardPreviewList: View {
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xs) {
                OptionCard("4", marker: "A", style: .code) {}
                OptionCard("22", marker: "B", status: .selected, style: .code) {}
                OptionCard("5\n1", marker: "C", status: .correct, style: .code) {}
                OptionCard("Error", marker: "D", status: .incorrect, style: .code) {}
                OptionCard("Skips the first item", status: .idle) {}
            }
            .padding(Spacing.screen)
        }
        .background(LearnColor.background)
    }
}

#Preview("Light") { OptionCardPreviewList() }

#Preview("Dark") { OptionCardPreviewList().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { OptionCardPreviewList().dynamicTypeSize(.accessibility5) }
