import DesignSystem
import Grading
import Models
import SwiftUI

/// One view per exercise type (docs/10-ios-app.md). Views collect an answer, call pure
/// grading from LearnKit, and report the result. They never decide correctness.
protocol ExerciseView: View {
    associatedtype Item: ExerciseItem
    init(item: Item, onAnswer: @escaping (AnswerResult) -> Void)
}

/// Shared layout for exercise screens (docs/19-screens.md, Exercise screens). The dark stage on
/// top holds the prompt and what it is about. The light area below is the learner's turn: the
/// answers, and a Check button until the answer is graded.
struct ExerciseScaffold<Content: View, Answer: View>: View {
    let prompt: Text
    let canCheck: Bool
    let isAnswered: Bool
    let onCheck: () -> Void
    /// The bottom button. "Check" unless the exercise does something livelier, like "Run it".
    var checkTitle: LocalizedStringKey = "Check"
    /// False when every tap is an answer already, so there is nothing to check.
    var showsCheck = true
    /// Id of a view inside the content to bring on screen when it changes. The result banner
    /// brings it back, instead of the end of the content.
    var scrollTarget: AnyHashable?
    /// Where the target lands. `nil` scrolls no more than needed to show it.
    var scrollAnchor: UnitPoint?
    /// A live line above the bottom button, such as what the request is doing right now.
    var caption: AnyView?
    @ViewBuilder let content: Content
    @ViewBuilder let answer: Answer

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var promptFocused: Bool
    @State private var position = ScrollPosition(idType: Never.self)
    /// The answer was scrolled above the result banner once.
    @State private var revealedAnswer = false
    /// Height of the part of the page that shows between the bars.
    @State private var visibleHeight: CGFloat = 0

    var body: some View {
        ScrollViewReader { reader in
            scroll(reader)
                .onChange(of: scrollTarget) { bringTargetIntoView(reader) }
        }
        .background(LearnColor.background)
    }

    /// Waits a moment, so new content is laid out first.
    private func bringTargetIntoView(_ reader: ScrollViewProxy) {
        guard let target = scrollTarget else { return }
        Task {
            try? await Task.sleep(for: .seconds(Motion.quick))
            withAnimation(reduceMotion ? nil : .easeInOut(duration: Motion.quick)) {
                reader.scrollTo(target, anchor: scrollAnchor)
            }
        }
    }

    private func scroll(_ reader: ScrollViewProxy) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                stage
                // No light area without answers in it.
                Group(subviews: answer) { answers in
                    if !answers.isEmpty {
                        VStack(alignment: .leading, spacing: Spacing.md) { answers }
                            // Its own height, also when the page is taller than the screen.
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, Spacing.screen)
                            .padding(.vertical, Spacing.sm)
                    }
                }
            }
            // A short stage fills the page, so the answers stay near the thumb.
            .frame(minHeight: visibleHeight)
        }
        .onScrollGeometryChange(for: CGFloat.self) {
            $0.containerSize.height
        } action: { visibleHeight = max(0, $1) }
        .scrollPosition($position)
        .scrollIndicatorsFlash(onAppear: true)
        // The result banner takes space from the bottom. Scroll up by as much, so the answer it
        // judges is right above it. After that the learner's own scrolling wins.
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentInsets.bottom } action: { old, new in
            guard isAnswered, new > old, !revealedAnswer || !position.isPositionedByUser else { return }
            revealedAnswer = true
            if scrollTarget != nil {
                bringTargetIntoView(reader)
            } else {
                withAnimation(reduceMotion ? nil : .spring(duration: Motion.quick)) { position.scrollTo(edge: .bottom) }
            }
        }
        // VoiceOver focus moves to the prompt on each new step (docs/19-screens.md, S13).
        .onAppear { promptFocused = true }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !isAnswered, showsCheck || caption != nil {
                VStack(spacing: Spacing.xs) {
                    if let caption { caption }
                    if showsCheck {
                        PrimaryButton(checkTitle, action: onCheck)
                            .disabled(!canCheck)
                    }
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.vertical, Spacing.sm)
                .background(LearnColor.background)
            }
        }
    }

    private var stage: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            prompt
                .font(LearnFont.title)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($promptFocused)
            content
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, Spacing.screen)
        .padding(.top, Spacing.sm)
        .padding(.bottom, Spacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .stageArea()
    }
}

nonisolated extension ExerciseLanguage {
    /// How `CodeBlock` highlights this language. Unknown languages render as plain text.
    var codeLanguage: CodeLanguage {
        CodeLanguage(rawValue: rawValue) ?? .plainText
    }
}
