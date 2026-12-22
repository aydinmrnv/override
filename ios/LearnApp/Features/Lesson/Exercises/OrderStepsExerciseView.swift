import DesignSystem
import Grading
import Models
import SwiftUI

/// Order the Steps (docs/05-exercise-types.md, docs/19-screens.md S19): numbered answer slots
/// on top, the shuffled pool below. Tap a pool step to add it to the answer, tap an answer step
/// to send it back. Answer steps also have "Move up" and "Move down" actions, so VoiceOver never
/// needs dragging. Check is enabled when every step is placed.
struct OrderStepsExerciseView: ExerciseView {
    private let item: OrderSteps
    private let onAnswer: (AnswerResult) -> Void

    /// Item indices in the learner's order.
    @State private var order: [Int] = []
    @State private var result: AnswerResult?
    /// The pool step VoiceOver is on, as an index into the items.
    @AccessibilityFocusState private var focusedStep: Int?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(item: OrderSteps, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
    }

    private var payload: OrderStepsPayload { item.payload }
    private var style: OptionCard.Style { item.language == .text ? .text : .code }

    var body: some View {
        ExerciseScaffold(
            prompt: Text(verbatim: payload.prompt),
            canCheck: order.count == payload.items.count,
            isAnswered: result != nil,
            onCheck: check
        ) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                sectionHeader(Text("Your order"))
                if order.isEmpty {
                    Text("Tap the steps below in order.")
                        .font(LearnFont.callout)
                        .foregroundStyle(LearnColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget, alignment: .leading)
                }
                ForEach(Array(order.enumerated()), id: \.element) { position, index in
                    OptionCard(
                        payload.items[index],
                        marker: "\(position + 1)",
                        status: status(at: position),
                        style: style,
                        accessibilityLabel: Text("Step \(position + 1): \(payload.items[index])")
                    ) {
                        remove(at: position)
                    }
                    .accessibilityHint(result == nil ? Text("Double tap to send it back.") : Text(verbatim: ""))
                    .accessibilityActions {
                        if result == nil, position > 0 {
                            Button(String(localized: "Move up", comment: "VoiceOver action: move a step one place earlier.")) {
                                move(from: position, to: position - 1)
                            }
                        }
                        if result == nil, position < order.count - 1 {
                            Button(String(localized: "Move down", comment: "VoiceOver action: move a step one place later.")) {
                                move(from: position, to: position + 1)
                            }
                        }
                    }
                }
            }
            .disabled(result != nil)
        } answer: {
            if !pool.isEmpty {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    sectionHeader(Text("Steps"))
                    ForEach(pool, id: \.self) { index in
                        OptionCard(
                            payload.items[index],
                            style: style,
                            accessibilityLabel: Text("Add step: \(payload.items[index])")
                        ) {
                            add(index)
                        }
                        .accessibilityFocused($focusedStep, equals: index)
                    }
                }
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: Motion.quick), value: order)
        .haptic(.selection, trigger: order)
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    /// Steps not placed yet, in the stored (shuffled) order.
    private var pool: [Int] {
        payload.items.indices.filter { !order.contains($0) }
    }

    private func sectionHeader(_ title: Text) -> some View {
        title
            .font(LearnFont.footnote.weight(.semibold))
            .foregroundStyle(LearnColor.textSecondary)
            .accessibilityAddTraits(.isHeader)
    }

    private func status(at position: Int) -> OptionCard.Status {
        guard let result else { return .idle }
        if result.isCorrect { return .correct }
        let key = payload.correctOrder
        return key.indices.contains(position) && key[position] == order[position] ? .correct : .incorrect
    }

    private func add(_ index: Int) {
        guard result == nil, !order.contains(index) else { return }
        order.append(index)
        announceStep(at: order.count - 1)
        focusedStep = Placement.nextUnplaced(after: index, count: payload.items.count) { order.contains($0) }
    }

    private func remove(at position: Int) {
        guard result == nil, order.indices.contains(position) else { return }
        let index = order.remove(at: position)
        Placement.announce(Placement.removedMessage(payload.items[index]))
        // The step is back in the pool only after this update, so focus follows it there.
        Task { focusedStep = index }
    }

    private func move(from: Int, to: Int) {
        guard result == nil, order.indices.contains(from), order.indices.contains(to) else { return }
        order.swapAt(from, to)
        announceStep(at: to)
    }

    private func announceStep(at position: Int) {
        let place = String(localized: "step \(position + 1)", comment: "VoiceOver: where a step went in Order the Steps, as in 'Open the link placed in step 2'.")
        Placement.announce(Placement.placedMessage(payload.items[order[position]], in: place))
    }

    private func check() {
        guard result == nil else { return }
        let graded = grade(item, order: order)
        result = graded
        onAnswer(graded)
    }
}

#Preview("Light") {
    OrderStepsExerciseView(item: StepPreviewData.orderSteps) { _ in }
}

#Preview("Dark, largest type") {
    OrderStepsExerciseView(item: StepPreviewData.orderSteps) { _ in }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
