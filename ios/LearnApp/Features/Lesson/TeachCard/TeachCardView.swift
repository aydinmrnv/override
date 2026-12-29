import DesignSystem
import Models
import SwiftUI

/// A teach card (docs/19-screens.md, S14): one idea in under 20 seconds. Title, 2 to 3
/// sentences, an optional tiny code example, an optional glossary term (underlined), an
/// optional "Based on" link, and one primary action. Never graded: no hearts, no XP.
/// A card with `steps` is a worked example: Next moves the picture, its title and its text along,
/// Back goes back, and "Got it" comes at the end. The lesson's title stays small at the top.
/// The picture fills the dark stage, and the words sit in the light area below it.
/// Teacher mode (docs/02-brand.md): the app is talking, so there is no AI badge.
///
/// VoiceOver reads the title (a header, focused on appear), then the body, then each code
/// line in order.
struct TeachCardView: View {
    let card: TeachCard
    /// Shown small at the top, unless the page's title already says the same.
    var lessonTitle: String?
    let onContinue: () -> Void

    /// 0 is the card itself, then one per worked example step.
    @State private var step = 0
    @AccessibilityFocusState private var titleFocused: Bool
    @AccessibilityFocusState private var textFocused: Bool
    @State private var position = ScrollPosition(idType: Never.self)
    /// Height of the part of the page that shows between the bars.
    @State private var visibleHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                stage
                if visual != nil, !pinsWords { words.padding(.vertical, Spacing.sm) }
            }
            .frame(minHeight: visibleHeight)
        }
        .onScrollGeometryChange(for: CGFloat.self) {
            $0.containerSize.height
        } action: { visibleHeight = max(0, $1) }
        .scrollBounceBehavior(.basedOnSize)
        .scrollPosition($position)
        // On a small iPhone a tall picture goes on below the words: the bar shows that it scrolls.
        .scrollIndicatorsFlash(trigger: step)
        .scrollIndicatorsFlash(onAppear: true)
        .background(LearnColor.background)
        // VoiceOver focus moves to the title on each new step (docs/19-screens.md, S13).
        .onAppear { titleFocused = true }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: Spacing.sm) {
                if pinsWords { words }
                controls.padding(.horizontal, Spacing.screen)
            }
            .padding(.top, pinsWords ? Spacing.md : Spacing.sm)
            .padding(.bottom, Spacing.sm)
            .background { LearnColor.background.ignoresSafeArea(edges: .bottom) }
        }
    }

    private var visual: TeachStep.Visual? { card.payload.visual(at: step) }

    /// The words stay in view under a picture that scrolls. At accessibility text sizes they are
    /// too tall for that and scroll with it. Until the first picture they are the stage.
    private var pinsWords: Bool { visual != nil && !dynamicTypeSize.isAccessibilitySize }

    private var stage: some View {
        VStack(spacing: Spacing.sm) {
            if let shownLessonTitle {
                Text(verbatim: shownLessonTitle)
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Spacing.screen)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Group {
                if let visual {
                    TeachVisualView(visual: visual, language: codeLanguage)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Spacing.screen)
                } else {
                    words
                }
            }
            .frame(maxHeight: .infinity)
        }
        .padding(.vertical, Spacing.sm)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .stageArea()
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: visual == nil ? Spacing.sm : Spacing.xs) {
            Text(verbatim: pageTitle)
                .font(visual == nil ? LearnFont.display : LearnFont.title)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($titleFocused)
                // Read with the title, where focus lands on Next and Back.
                .accessibilityValue(hasPageTitles ? stepPosition : Text(verbatim: ""))
                .id(pageTitle)
                .transition(.opacity)
            Text(shownText)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityFocused($textFocused)
                // Without page titles focus lands here, so this is where the position is read.
                .accessibilityValue(isWorkedExample && !hasPageTitles ? stepPosition : Text(verbatim: ""))
                .id(step)
                .transition(.opacity)
            if isLastStep, let source = card.basedOn.first {
                SourceLink(source)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, Spacing.screen)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var codeLanguage: CodeLanguage {
        card.language?.codeLanguage ?? .plainText
    }

    private var pageTitle: String { card.payload.title(at: step) }
    private var hasPageTitles: Bool { card.payload.steps.contains { $0.title != nil } }

    /// `nil` on cards whose title is the lesson's, so it never stands there twice.
    private var shownLessonTitle: String? { lessonTitle == card.payload.title ? nil : lessonTitle }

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
        // VoiceOver goes to what is new: the page's title, or the text under a title that stays.
        if hasPageTitles { titleFocused = true } else { textFocused = true }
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
    TeachCardView(card: TeachCardPreviewData.workedExample, lessonTitle: "What happens when you tap Buy") {}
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
            title: "A customer taps Buy",
            body: "Your phone does not do the work alone. It sends a request to a server.",
            steps: [
                TeachStep(
                    title: "The browser asks the server",
                    text: "The browser sends the request.",
                    flow: TeachStep.Flow(items: ["Browser", "Server", "Database"], active: 0)
                ),
                TeachStep(
                    title: "The server saves the order",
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
