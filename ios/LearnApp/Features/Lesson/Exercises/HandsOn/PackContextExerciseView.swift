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
    @State private var hasChanged = false
    @State private var result: AnswerResult?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(item: PackContext, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
        _included = State(initialValue: item.payload.startsFull == true ? Set(item.payload.items.map(\.id)) : [])
    }

    private var payload: PackContextPayload { item.payload }
    private var cost: Int { payload.cost(of: included) }
    private var isOver: Bool { cost > payload.budget }
    /// A memory file opens over budget on purpose, so it is not a mistake until the first tap.
    private var isUntouched: Bool { payload.startsFull == true && !hasChanged }
    private var showsError: Bool { isOver && !isUntouched }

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
        }
        .haptic(.selection, trigger: included)
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    private var meter: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            meterHeader
            ProgressView(value: Double(min(cost, payload.budget)), total: Double(payload.budget))
                .tint(showsError ? LearnColor.error : LearnColor.accent)
                .accessibilityHidden(true)
            if isOver { overage }
        }
        .padding(Spacing.card)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .animation(.easeOut(duration: Motion.quick), value: included)
    }

    /// The count sits below its label at accessibility sizes, where both don't fit on one line.
    private var meterHeader: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xxs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Spacing.xs))
        return layout {
            Group { payload.unit == .tokens ? Text("Context") : Text("Memory file") }
                .frame(maxWidth: .infinity, alignment: .leading)
            usage
                .monospacedDigit()
                .foregroundStyle(showsError ? LearnColor.error : LearnColor.textSecondary)
                .contentTransition(.numericText())
        }
        .font(LearnFont.footnote.weight(.semibold))
        .foregroundStyle(LearnColor.textPrimary)
    }

    @ViewBuilder private var overage: some View {
        let over = cost - payload.budget
        if isUntouched {
            Group { payload.unit == .tokens ? Text("Cut \(over) tokens to fit.") : Text("Cut \(over) lines to fit.") }
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textSecondary)
        } else {
            Label {
                payload.unit == .tokens ? Text("Over by \(over) tokens. Take something out.") : Text("Over by \(over) lines. Take something out.")
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .accessibilityHidden(true)
            }
            .font(LearnFont.callout)
            .foregroundStyle(LearnColor.error)
        }
    }

    private var usage: Text {
        let used = cost.formatted()
        let budget = payload.budget.formatted()
        return payload.unit == .tokens ? Text("\(used) of \(budget) tokens") : Text("\(used) of \(budget) lines")
    }

    private func toggle(_ id: String) {
        guard result == nil else { return }
        hasChanged = true
        if included.contains(id) { included.remove(id) } else { included.insert(id) }
    }

    private func check() {
        guard result == nil, !included.isEmpty, !isOver else { return }
        let graded = grade(item, includedIds: included)
        result = graded
        onAnswer(graded)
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
