import DesignSystem
import Grading
import Models
import SwiftUI

/// Sort It (docs/05-exercise-types.md): put each item in its group. Each item has a group
/// picker, which works the same with VoiceOver as with touch (no dragging needed).
struct SortItExerciseView: ExerciseView {
    private let item: SortIt
    private let onAnswer: (AnswerResult) -> Void

    @State private var assignments: [String: String] = [:]
    @State private var result: AnswerResult?

    init(item: SortIt, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
    }

    private var payload: SortItPayload { item.payload }

    var body: some View {
        ExerciseScaffold(
            prompt: Text(verbatim: payload.prompt),
            canCheck: payload.items.allSatisfy { assignments[$0.id] != nil },
            isAnswered: result != nil,
            onCheck: check
        ) {
            EmptyView()
        } answer: {
            VStack(spacing: Spacing.xs) {
                ForEach(payload.items) { entry in
                    PickerRow(
                        text: entry.text,
                        choiceLabel: payload.groups.first { $0.id == assignments[entry.id] }?.label,
                        placeholder: Text("Choose a group"),
                        outcome: outcome(of: entry)
                    ) {
                        ForEach(payload.groups) { group in
                            Button(group.label) { assignments[entry.id] = group.id }
                        }
                    }
                }
            }
            .disabled(result != nil)
        }
        .haptic(.selection, trigger: assignments)
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    private func outcome(of entry: SortItPayload.Item) -> PickOutcome? {
        guard result != nil else { return nil }
        return assignments[entry.id] == entry.group ? .correct : .incorrect
    }

    private func check() {
        guard result == nil else { return }
        let graded = grade(item, assignments: assignments)
        result = graded
        onAnswer(graded)
    }
}

/// A row of content text with a menu to choose its group or chip. Shows a result icon after
/// checking, never color alone.
/// Whether a picked group or chip was right, after checking.
enum PickOutcome { case correct, incorrect }

struct PickerRow<MenuContent: View>: View {
    let text: String
    let choiceLabel: String?
    let placeholder: Text
    let outcome: PickOutcome?
    @ViewBuilder let menu: MenuContent

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                Text(verbatim: text)
                    .font(LearnFont.body)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let outcome {
                    Image(systemName: outcome == .correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(outcome == .correct ? LearnColor.success : LearnColor.error)
                        .accessibilityLabel(outcome == .correct ? Text("Correct") : Text("Incorrect"))
                }
            }
            Menu {
                menu
            } label: {
                HStack(spacing: Spacing.xxs) {
                    if let choiceLabel {
                        Text(verbatim: choiceLabel)
                    } else {
                        placeholder
                    }
                    Image(systemName: "chevron.up.chevron.down")
                        .accessibilityHidden(true)
                }
                .font(LearnFont.callout.weight(.semibold))
                .foregroundStyle(LearnColor.accent)
                .frame(minHeight: Size.minTouchTarget)
            }
        }
        .padding(.horizontal, Spacing.card)
        .padding(.vertical, Spacing.xs)
        .background(LearnColor.surfaceElevated, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                .strokeBorder(LearnColor.border, lineWidth: Size.borderWidth)
        )
    }
}

#Preview("Light") {
    SortItExerciseView(item: PromptingPreviewData.sortIt) { _ in }
}

#Preview("Dark, largest type") {
    SortItExerciseView(item: PromptingPreviewData.sortIt) { _ in }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
