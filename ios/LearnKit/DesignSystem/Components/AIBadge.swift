import SwiftUI

/// The AI's two modes (docs/02-brand.md, docs/11-design.md "AI badge"):
///
/// - Teacher mode (teach cards, explanations, hints) is the app talking. Plain surfaces, no badge.
/// - Confident mode (anything the AI produced: answers, drafts, code, reactions) always carries
///   `AIBadge`. Longer output sits in an `AIOutputCard`, whose dashed outline says "check this".
///
/// The badge is a small ink chip (`textPrimary` fill, `background` text), not the accent:
/// the accent is the app's color, and the AI must never look like the app vouching for it.
public struct AIBadge: View {
    public init() {}

    public var body: some View {
        Text("AI", bundle: .module, comment: "Badge marking AI output.")
            .font(LearnFont.caption.weight(.heavy))
            .fontDesign(.monospaced)
            .foregroundStyle(LearnColor.background)
            .padding(.horizontal, Spacing.xs)
            .padding(.vertical, Spacing.xxs / 2)
            .background(LearnColor.textPrimary, in: Capsule())
            .accessibilityLabel(Text("AI", bundle: .module))
    }
}

/// The label next to the badge, one per kind of AI output (docs/02-brand.md).
public enum AIOutputKind: Sendable {
    /// Text answers: summaries, emails, facts, plans.
    case text
    /// Code (AI for Coding track).
    case code
    /// A real recorded or live output shown after an answer.
    case actual

    var label: Text {
        switch self {
        case .text: Text("AI said this", bundle: .module, comment: "Label above a text answer the AI gave.")
        case .code: Text("AI wrote this", bundle: .module, comment: "Label above code the AI wrote.")
        case .actual: Text("What the AI actually said", bundle: .module, comment: "Label above a real recorded or live AI output shown after an answer.")
        }
    }
}

/// Header for AI output: the badge plus its label. VoiceOver reads it as one header.
public struct AIOutputHeader: View {
    private let kind: AIOutputKind

    public init(_ kind: AIOutputKind) {
        self.kind = kind
    }

    public var body: some View {
        HStack(spacing: Spacing.xs) {
            AIBadge()
                .accessibilityHidden(true)
            kind.label
                .font(LearnFont.footnote)
                .foregroundStyle(LearnColor.textSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Confident mode container for AI output that is not code (CodeBlock has its own header).
/// Same surface as other cards, with a dashed outline instead of a solid one.
public struct AIOutputCard<Content: View>: View {
    private let kind: AIOutputKind
    private let content: Content

    public init(_ kind: AIOutputKind = .text, @ViewBuilder content: () -> Content) {
        self.kind = kind
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            AIOutputHeader(kind)
            content
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LearnColor.surface, in: shape)
        .overlay(shape.strokeBorder(LearnColor.textTertiary, style: StrokeStyle(lineWidth: Size.borderWidth, dash: Self.dash)))
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
    }

    /// Dash and gap lengths of the outline, in points.
    private static var dash: [CGFloat] { [Spacing.xxs, Spacing.xxs] }
}

#Preview("AI output") {
    VStack(alignment: .leading, spacing: Spacing.md) {
        AIOutputCard {
            Text(verbatim: "The article says the bridge opened in 1932 and carries 160,000 cars a day.")
        }
        AIOutputCard(.actual) {
            Text(verbatim: "Here are three subject lines for your email.")
        }
        AIOutputHeader(.code)
    }
    .padding(Spacing.screen)
    .background(LearnColor.background)
}

#Preview("AI output, dark, large text") {
    AIOutputCard {
        Text(verbatim: "Trust me, it's all in there.")
    }
    .padding(Spacing.screen)
    .background(LearnColor.background)
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility3)
}
