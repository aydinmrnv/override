import DesignSystem
import Models
import SwiftUI

/// A teach card (docs/19-screens.md, S14): one idea in under 20 seconds. Title, 2 to 3
/// sentences, an optional tiny code example, an optional glossary term (underlined), an
/// optional "Based on" link, and one primary action. Never graded: no hearts, no XP.
/// A card with `steps` is a worked example: Next moves the picture and its text along, Back
/// goes back, and "Got it" comes at the end.
/// Teacher mode (docs/02-brand.md): the app is talking, so there is no AI badge.
///
/// VoiceOver reads the title (a header, focused on appear), then the body, then each code
/// line in order.
struct TeachCardView: View {
    let card: TeachCard
    let onContinue: () -> Void

    /// 0 is the card itself, then one per worked example step.
    @State private var step = 0
    @AccessibilityFocusState private var titleFocused: Bool
    @AccessibilityFocusState private var textFocused: Bool
    @State private var position = ScrollPosition(idType: Never.self)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                Text(verbatim: card.payload.title)
                    .font(LearnFont.prompt)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($titleFocused)
                Text(shownText)
                    .font(LearnFont.body)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityFocused($textFocused)
                    // Focus lands here on Next and Back, so this is where the position is read.
                    .accessibilityValue(isWorkedExample ? stepPosition : Text(verbatim: ""))
                    .id(step)
                    .transition(.opacity)
                if let visual = card.payload.visual(at: step) {
                    TeachVisualView(visual: visual, language: codeLanguage)
                }
                if isLastStep, let source = card.basedOn.first {
                    Link(destination: source.url) {
                        Text("Based on \(source.label)", comment: "Link to the source a teach card or exercise is grounded in.")
                            .font(LearnFont.footnote)
                            .foregroundStyle(LearnColor.accent)
                            .multilineTextAlignment(.leading)
                            .frame(minWidth: Size.minTouchTarget, minHeight: Size.minTouchTarget, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollPosition($position)
        .background(LearnColor.background)
        // VoiceOver focus moves to the title on each new step (docs/19-screens.md, S13).
        .onAppear { titleFocused = true }
        .safeAreaInset(edge: .bottom) {
            controls
                .padding(.horizontal, Spacing.screen)
                .padding(.vertical, Spacing.xs)
                .softEdgeBar(.bottom)
        }
    }

    private var codeLanguage: CodeLanguage {
        card.language?.codeLanguage ?? .plainText
    }

    private var isWorkedExample: Bool { !card.payload.steps.isEmpty }
    private var isLastStep: Bool { step >= card.payload.steps.count }

    /// "Step 2 of 4". The card itself is step 1.
    private var stepPosition: Text { Text("Step \(step + 1) of \(card.payload.steps.count + 1)") }

    private var shownText: AttributedString {
        step == 0
            ? TeachCardText.body(card.payload.body, glossaryTerm: card.payload.glossaryTerm)
            : AttributedString(card.payload.steps[step - 1].text)
    }

    private var controls: some View {
        VStack(spacing: Spacing.xs) {
            if isWorkedExample {
                HStack(spacing: Spacing.sm) {
                    if step > 0 {
                        Button("Back") { move(by: -1) }
                            .buttonStyle(.learnText(alignment: .leading))
                    }
                    Spacer(minLength: 0)
                    stepPosition
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                        .monospacedDigit()
                        // Read with the step's text instead.
                        .accessibilityHidden(true)
                }
                // The same height with and without Back, so the text above never jumps.
                .frame(minHeight: Size.minTouchTarget)
            }
            if isLastStep {
                PrimaryButton("Got it", action: onContinue)
            } else {
                PrimaryButton("Next") { move(by: 1) }
            }
        }
    }

    private func move(by offset: Int) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: Motion.quick)) { step += offset }
        position.scrollTo(edge: .top)
        // VoiceOver goes to the new text, not back to the title.
        textFocused = true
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

#Preview("Worked example") {
    TeachCardView(card: TeachCardPreviewData.workedExample) {}
}

#Preview("Every picture") {
    TeachCardView(card: TeachPicturePreviewData.card) {}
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

    static let workedExample = TeachCard(
        id: "tc_preview_0003",
        unitId: "s05",
        payload: TeachCardPayload(
            title: "What happens when you tap Buy",
            body: "Your phone does not do the work alone. It sends a request to a server.",
            steps: [
                TeachStep(
                    text: "The browser sends the request.",
                    flow: TeachStep.Flow(items: ["Browser", "Server", "Database"], active: 0)
                ),
                TeachStep(
                    text: "The server saves one new row.",
                    table: DataTable(name: "orders", columns: ["id", "item"], rows: [["1", "Mug"], ["2", "Lamp"]]),
                    highlight: [1]
                ),
            ]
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
