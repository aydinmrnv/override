import DesignSystem
import Models
import SwiftUI

/// A teach card (docs/19-screens.md, S14): one idea in under 20 seconds. Title, 2 to 3
/// sentences, an optional tiny code example, an optional glossary term (underlined), an
/// optional "Based on" link, and one primary action. Never graded: no hearts, no XP.
/// Teacher mode (docs/02-brand.md): the app is talking, so there is no AI badge.
///
/// VoiceOver reads the title (a header, focused on appear), then the body, then each code
/// line in order.
struct TeachCardView: View {
    let card: TeachCard
    let onContinue: () -> Void

    @AccessibilityFocusState private var titleFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                Text(verbatim: card.payload.title)
                    .font(LearnFont.prompt)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($titleFocused)
                Text(TeachCardText.body(card.payload.body, glossaryTerm: card.payload.glossaryTerm))
                    .font(LearnFont.body)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let code = card.payload.code {
                    CodeBlock(code, language: codeLanguage, mode: codeMode)
                }
                if let source = card.basedOn.first {
                    Link(destination: source.url) {
                        Text("Based on \(source.label)", comment: "Link to the source a teach card or exercise is grounded in.")
                            .font(LearnFont.footnote)
                            .foregroundStyle(LearnColor.accent)
                            .frame(minHeight: Size.minTouchTarget, alignment: .leading)
                    }
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(LearnColor.background)
        // VoiceOver focus moves to the title on each new step (docs/19-screens.md, S13).
        .onAppear { titleFocused = true }
        .safeAreaInset(edge: .bottom) {
            PrimaryButton("Got it", action: onContinue)
                .padding(.horizontal, Spacing.screen)
                .padding(.vertical, Spacing.xs)
                .background(LearnColor.background)
        }
    }

    private var codeLanguage: CodeLanguage {
        card.language?.codeLanguage ?? .plainText
    }

    private var codeMode: CodeBlock.Mode {
        guard let line = card.payload.highlightLine else { return .readOnly }
        return .highlight([.emphasis(line)])
    }
}

/// Teach card text helpers, kept pure so they can be tested.
nonisolated enum TeachCardText {
    /// The body with the first occurrence of `glossaryTerm` underlined (case-insensitive).
    /// Unchanged when there is no term or the body doesn't contain it.
    static func body(_ body: String, glossaryTerm: String?) -> AttributedString {
        var text = AttributedString(body)
        guard let glossaryTerm, !glossaryTerm.isEmpty,
              let range = text.range(of: glossaryTerm, options: [.caseInsensitive, .diacriticInsensitive])
        else { return text }
        text[range].underlineStyle = .single
        return text
    }
}

#Preview("Light") {
    TeachCardView(card: TeachCardPreviewData.withCode) {}
}

#Preview("Dark") {
    TeachCardView(card: TeachCardPreviewData.withCode) {}
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    TeachCardView(card: TeachCardPreviewData.withCode) {}
        .dynamicTypeSize(.accessibility5)
}

#Preview("No code") {
    TeachCardView(card: TeachCardPreviewData.textOnly) {}
}

nonisolated enum TeachCardPreviewData {
    static let withCode = TeachCard(
        id: "tc_preview_0001",
        unitId: "u01",
        concepts: ["types"],
        language: .javascript,
        basedOn: [BasedOn(label: "MDN: Strings", url: URL(string: "https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/String")!)],
        payload: TeachCardPayload(
            title: "Strings and numbers",
            body: "Text in quotes is a string, even when it looks like a number. Adding a string and a number joins them.",
            code: ["let a = \"2\";", "let b = a + 2;", "console.log(b); // \"22\""],
            glossaryTerm: "string",
            highlightLine: 1
        )
    )

    static let textOnly = TeachCard(
        id: "tc_preview_0002",
        unitId: "u01",
        payload: TeachCardPayload(
            title: "Code runs in order",
            body: "The computer reads code from the top line down. Each line finishes before the next one starts."
        )
    )
}
