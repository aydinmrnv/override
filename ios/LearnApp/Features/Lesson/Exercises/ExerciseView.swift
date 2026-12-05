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

/// Shared layout for exercise screens (docs/19-screens.md, Exercise screens): prompt,
/// content (code is the hero), answer area, and a Check button until the answer is graded.
struct ExerciseScaffold<Content: View, Answer: View>: View {
    let prompt: Text
    let canCheck: Bool
    let isAnswered: Bool
    let onCheck: () -> Void
    @ViewBuilder let content: Content
    @ViewBuilder let answer: Answer

    @AccessibilityFocusState private var promptFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                prompt
                    .font(LearnFont.prompt)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($promptFocused)
                content
                answer
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.sm)
        }
        .background(LearnColor.background)
        // VoiceOver focus moves to the prompt on each new step (docs/19-screens.md, S13).
        .onAppear { promptFocused = true }
        .safeAreaInset(edge: .bottom) {
            if !isAnswered {
                PrimaryButton("Check", action: onCheck)
                    .disabled(!canCheck)
                    .padding(.horizontal, Spacing.screen)
                    .padding(.vertical, Spacing.xs)
                    .background(LearnColor.background)
            }
        }
    }
}

nonisolated extension ExerciseLanguage {
    /// How `CodeBlock` highlights this language. Unknown languages render as plain text.
    var codeLanguage: CodeLanguage {
        CodeLanguage(rawValue: rawValue) ?? .plainText
    }
}

nonisolated extension Optional where Wrapped == ExerciseLanguage {
    /// Items with no `language` (types with no code) render any code as plain text.
    var codeLanguage: CodeLanguage {
        map(\.codeLanguage) ?? .plainText
    }
}
