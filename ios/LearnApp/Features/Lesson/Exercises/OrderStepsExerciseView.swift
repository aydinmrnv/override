import DesignSystem
import Grading
import Models
import SwiftUI

/// Order the Steps (docs/05-exercise-types.md, docs/19-screens.md S19): numbered answer slots
/// on top, the shuffled pool below. Tap a pool step to add it to the answer, tap an answer step
/// to send it back, or drag its grip to another place. Answer steps also have "Move up" and
/// "Move down" actions, so VoiceOver never needs dragging. Check is enabled when every step is placed.
struct OrderStepsExerciseView: ExerciseView {
    private let item: OrderSteps
    private let onAnswer: (AnswerResult) -> Void

    /// Item indices in the learner's order.
    @State private var order: [Int] = []
    @State private var result: AnswerResult?
    @State private var drag: OrderDrag?
    /// The step dragged last, by item index. It stays above the others while it lands.
    @State private var lifted: Int?
    /// Height of each placed step, by item index.
    @State private var heights: [Int: CGFloat] = [:]
    /// The pool step VoiceOver is on, as an index into the items.
    @AccessibilityFocusState private var focusedStep: Int?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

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
                ForEach(Array(order.enumerated()), id: \.element) { position, index in
                    placedStep(index, at: position)
                }
            }
            .disabled(result != nil)
        } answer: {
            if !pool.isEmpty {
                VStack(alignment: .leading, spacing: Spacing.xs) {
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
        .haptic(.selection, trigger: drag?.target) { old, new in old != nil && new != nil }
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    /// A placed step and its grip. While one is dragged it floats over the others, which make room.
    private func placedStep(_ index: Int, at position: Int) -> some View {
        let isDragged = drag?.from == position
        // At accessibility text sizes the words need the width. Tapping still reorders.
        let hasGrip = !dynamicTypeSize.isAccessibilitySize
        return OptionCard(
            payload.items[index],
            marker: "\((drag?.shownPosition(of: position) ?? position) + 1)",
            status: isDragged ? .selected : status(at: position),
            style: style,
            trailingImage: hasGrip ? "line.3.horizontal" : nil,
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
        .overlay(alignment: .trailing) {
            if result == nil, hasGrip {
                OrderDragHandle(
                    onDrag: { follow($0, from: position) },
                    onDrop: { drop(from: position) },
                    onCancel: { if drag?.from == position { drag = nil } }
                )
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights[index] = $0 }
        .offset(y: drag?.offset(of: position) ?? 0)
        .animation(reduceMotion || isDragged ? nil : .spring(duration: Motion.quick), value: drag?.target)
        .zIndex(lifted == index ? 1 : 0)
    }

    /// Steps not placed yet, in the stored (shuffled) order.
    private var pool: [Int] {
        payload.items.indices.filter { !order.contains($0) }
    }

    private func status(at position: Int) -> OptionCard.Status {
        guard let result else { return .idle }
        if result.isCorrect { return .correct }
        let key = payload.correctOrder
        return key.indices.contains(position) && key[position] == order[position] ? .correct : .incorrect
    }

    private func add(_ index: Int) {
        guard result == nil, drag == nil, !order.contains(index) else { return }
        order.append(index)
        announceStep(at: order.count - 1)
        focusedStep = Placement.nextUnplaced(after: index, count: payload.items.count) { order.contains($0) }
    }

    private func remove(at position: Int) {
        guard result == nil, drag == nil, order.indices.contains(position) else { return }
        let index = order.remove(at: position)
        Placement.announce(Placement.removedMessage(payload.items[index]))
        // The step is back in the pool only after this update, so focus follows it there.
        Task { focusedStep = index }
    }

    private func move(from: Int, to: Int) {
        guard result == nil, order.indices.contains(from), order.indices.contains(to) else { return }
        let index = order.remove(at: from)
        order.insert(index, at: to)
        announceStep(at: to)
    }

    /// The finger moved. The row heights are read once, when the drag starts.
    private func follow(_ translation: CGFloat, from position: Int) {
        guard result == nil, order.indices.contains(position) else { return }
        if drag == nil {
            lifted = order[position]
            drag = OrderDrag(
                from: position, translation: translation,
                heights: order.map { heights[$0] ?? 0 }, spacing: Spacing.xs
            )
        } else if drag?.from == position {
            drag?.translation = translation
        }
    }

    /// Another finger letting go of its own grip changes nothing.
    private func drop(from position: Int) {
        guard let drag, drag.from == position else { return }
        self.drag = nil
        if drag.target != drag.from { move(from: drag.from, to: drag.target) }
    }

    private func announceStep(at position: Int) {
        let place = String(localized: "step \(position + 1)", comment: "VoiceOver: where a step went in Order the Steps, as in 'Open the link placed in step 2'.")
        Placement.announce(Placement.placedMessage(payload.items[order[position]], in: place))
    }

    private func check() {
        guard result == nil, drag == nil else { return }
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
