import DesignSystem
import Grading
import Models
import SwiftUI

/// Pack the Context (docs/05-exercise-types.md): pick what the AI should see for a task, or
/// trim a memory file, while a meter shows how much of the budget is used.
struct PackContextExerciseView: ExerciseView {
    private let item: PackContext
    private let onAnswer: (AnswerResult) -> Void

    @State private var included: Set<String>
    @State private var result: AnswerResult?

    init(item: PackContext, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
        _included = State(initialValue: item.payload.startsFull == true ? Set(item.payload.items.map(\.id)) : [])
    }

    private var payload: PackContextPayload { item.payload }
    private var cost: Int { payload.cost(of: included) }
    private var isOver: Bool { cost > payload.budget }

    var body: some View {
        ExerciseScaffold(
            prompt: Text(verbatim: payload.prompt),
            canCheck: !included.isEmpty && !isOver,
            isAnswered: result != nil,
            onCheck: check
        ) {
            meter
        } answer: {
            VStack(spacing: Spacing.xs) {
                ForEach(payload.items) { entry in
                    PackRow(
                        item: entry,
                        unit: payload.unit,
                        isIncluded: included.contains(entry.id),
                        isGraded: result != nil
                    ) {
                        toggle(entry.id)
                    }
                }
            }
            .disabled(result != nil)
        }
        .haptic(.selection, trigger: included)
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    private var meter: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                payload.unit == .tokens ? Text("Context") : Text("Memory file")
                Spacer()
                usage
                    .monospacedDigit()
                    .foregroundStyle(isOver ? LearnColor.error : LearnColor.textSecondary)
                    .contentTransition(.numericText())
            }
            .font(LearnFont.footnote.weight(.semibold))
            .foregroundStyle(LearnColor.textPrimary)
            ProgressView(value: Double(min(cost, payload.budget)), total: Double(payload.budget))
                .tint(isOver ? LearnColor.error : LearnColor.accent)
                .accessibilityHidden(true)
            if isOver {
                Label("Over budget. Take something out.", systemImage: "exclamationmark.triangle.fill")
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.error)
            }
        }
        .padding(Spacing.card)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .animation(.easeOut(duration: Motion.quick), value: included)
    }

    private var usage: Text {
        let used = cost.formatted()
        let budget = payload.budget.formatted()
        return payload.unit == .tokens ? Text("\(used) of \(budget) tokens") : Text("\(used) of \(budget) lines")
    }

    private func toggle(_ id: String) {
        guard result == nil else { return }
        if included.contains(id) { included.remove(id) } else { included.insert(id) }
    }

    private func check() {
        guard result == nil, !included.isEmpty, !isOver else { return }
        let graded = grade(item, includedIds: included)
        result = graded
        onAnswer(graded)
    }
}

/// One thing that can go in: tap to add, tap again to take out. After checking it says why.
private struct PackRow: View {
    let item: PackContextPayload.Item
    let unit: PackContextPayload.Unit
    let isIncluded: Bool
    let isGraded: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                Image(systemName: icon)
                    .font(LearnFont.headline)
                    .foregroundStyle(tint)
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(verbatim: item.title)
                        .font(unit == .lines ? LearnFont.codeLineNumber : LearnFont.body)
                        .strikethrough(unit == .lines && !isIncluded)
                        .foregroundStyle(isIncluded || unit == .tokens ? LearnColor.textPrimary : LearnColor.textSecondary)
                    if isGraded {
                        Text(verbatim: item.why)
                            .font(LearnFont.footnote)
                            .foregroundStyle(LearnColor.textSecondary)
                    } else if let detail = item.detail {
                        Text(verbatim: detail)
                            .font(LearnFont.footnote)
                            .foregroundStyle(LearnColor.textSecondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: item.cost.formatted())
                    .font(LearnFont.footnote)
                    .monospacedDigit()
                    .foregroundStyle(LearnColor.textSecondary)
            }
            .padding(.horizontal, Spacing.card)
            .padding(.vertical, Spacing.xs)
            .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget, alignment: .leading)
            .background(isIncluded || isGraded ? tint.opacity(OptionCardMetrics.tintOpacity) : LearnColor.surface, in: shape)
            .overlay { shape.strokeBorder(isIncluded || isGraded ? tint : LearnColor.border, lineWidth: Size.borderWidth) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(value)
        .accessibilityAddTraits(isIncluded ? .isSelected : [])
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
    }

    /// Whether leaving it in or out was fine.
    private var isRight: Bool {
        switch item.keep {
        case .must: isIncluded
        case .ok: true
        case .cut: !isIncluded
        }
    }

    private var icon: String {
        if isGraded { return isRight ? "checkmark.circle.fill" : "xmark.circle.fill" }
        return isIncluded ? "checkmark.square.fill" : "square"
    }

    private var tint: Color {
        if isGraded { return isRight ? LearnColor.success : LearnColor.error }
        return isIncluded ? LearnColor.accent : LearnColor.textTertiary
    }

    private var value: Text {
        guard isGraded else { return isIncluded ? Text("In") : Text("Out") }
        return isRight ? Text("Correct") : Text("Incorrect")
    }
}

#Preview("Context") {
    PackContextExerciseView(item: HandsOnPreviewData.pack) { _ in }
}

#Preview("Memory file, dark") {
    PackContextExerciseView(item: HandsOnPreviewData.memory) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("Largest type") {
    PackContextExerciseView(item: HandsOnPreviewData.pack) { _ in }
        .dynamicTypeSize(.accessibility5)
}
