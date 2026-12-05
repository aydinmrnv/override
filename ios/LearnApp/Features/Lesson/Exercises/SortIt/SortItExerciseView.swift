import DesignSystem
import Grading
import Models
import SwiftUI

/// Sort It, "Where does this live?" (docs/05-exercise-types.md, Sort It): tap an item, then
/// tap a group to place it. Dragging an item onto a group also works but is never required.
/// Tapping a placed item sends it back to the tray. Check is enabled when the tray is empty.
struct SortItExerciseView: ExerciseView {
    private let item: SortIt
    private let onAnswer: (AnswerResult) -> Void

    /// Item indices in display order, shuffled once per appearance.
    @State private var order: [Int]
    /// Item index to group index.
    @State private var placements: [Int: Int] = [:]
    @State private var selected: Int?
    @State private var result: AnswerResult?
    @Namespace private var chipSpace

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(item: SortIt, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
        _order = State(initialValue: item.payload.items.indices.shuffled())
    }

    private var payload: SortItPayload { item.payload }
    private var tray: [Int] { order.filter { placements[$0] == nil } }

    var body: some View {
        ExerciseScaffold(
            prompt: Text(verbatim: payload.prompt),
            canCheck: tray.isEmpty,
            isAnswered: result != nil,
            onCheck: check
        ) {
            if !tray.isEmpty { trayView }
        } answer: {
            groupsView
        }
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    // MARK: - Tray and groups

    private var trayView: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Tap an item, then tap a group.", comment: "Sort It: how to place items, above the tray.")
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            FlowLayout(spacing: Spacing.xs) {
                ForEach(tray, id: \.self, content: chip)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dropDestination(for: String.self) { values, _ in
            guard result == nil, let index = values.first.flatMap(Int.init), payload.items.indices.contains(index) else { return false }
            move { placements[index] = nil }
            return true
        }
    }

    @ViewBuilder
    private var groupsView: some View {
        // Side by side when there are 2 groups at regular text sizes, otherwise stacked.
        if payload.groups.count == 2 && !dynamicTypeSize.isAccessibilitySize {
            HStack(alignment: .top, spacing: Spacing.xs) { groupBoxes }
        } else {
            VStack(spacing: Spacing.xs) { groupBoxes }
        }
    }

    private var groupBoxes: some View {
        ForEach(payload.groups.indices, id: \.self) { group in
            let members = order.filter { placements[$0] == group }
            SortItGroupBox(
                label: payload.groups[group],
                count: members.count,
                canPlace: selected != nil && result == nil,
                onPlace: { placeSelected(in: group) }
            ) {
                FlowLayout(spacing: Spacing.xs) {
                    ForEach(members, id: \.self, content: chip)
                }
            }
            .dropDestination(for: String.self) { values, _ in
                guard result == nil, let index = values.first.flatMap(Int.init), payload.items.indices.contains(index) else { return false }
                move { place(index, in: group) }
                return true
            }
        }
    }

    // MARK: - Items

    private func chip(_ index: Int) -> some View {
        SortItChip(text: payload.items[index].text, status: status(of: index)) { tap(index) }
            .matchedGeometryEffect(id: index, in: chipSpace)
            .draggable(String(index))
            .accessibilityLabel(accessibilityLabel(of: index))
            .accessibilityAddTraits(selected == index ? .isSelected : [])
            .accessibilityActions {
                if result == nil {
                    ForEach(payload.groups.indices, id: \.self) { group in
                        if placements[index] != group {
                            Button(String(localized: "Move to \(payload.groups[group])", comment: "Sort It: VoiceOver action that places an item in a group. The value is a group label.")) {
                                move { place(index, in: group) }
                            }
                        }
                    }
                }
            }
    }

    private func status(of index: Int) -> SortItChip.Status {
        guard result != nil else { return selected == index ? .selected : .idle }
        // Grading decides which items are wrong; the view only shows it.
        guard misplacedItems(item, placements: placements).contains(index) else { return .correct }
        return .misplaced(belongsIn: payload.groups[payload.items[index].group])
    }

    private func accessibilityLabel(of index: Int) -> Text {
        let text = payload.items[index].text
        guard let group = placements[index] else {
            return Text("\(text), not placed", comment: "Sort It: VoiceOver label of an item in the tray.")
        }
        let label = payload.groups[group]
        switch status(of: index) {
        case .correct:
            return Text("\(text), in \(label), correct", comment: "Sort It: VoiceOver label of a correctly placed item after checking.")
        case .misplaced(let belongsIn):
            return Text("\(text), in \(label), belongs in \(belongsIn)", comment: "Sort It: VoiceOver label of a misplaced item after checking.")
        case .idle, .selected:
            return Text("\(text), in \(label)", comment: "Sort It: VoiceOver label of a placed item. The second value is a group label.")
        }
    }

    // MARK: - Actions

    private func tap(_ index: Int) {
        guard result == nil else { return }
        if placements[index] != nil {
            move { placements[index] = nil }
        } else {
            selected = selected == index ? nil : index
        }
    }

    private func placeSelected(in group: Int) {
        guard result == nil, let index = selected else { return }
        move { place(index, in: group) }
    }

    private func place(_ index: Int, in group: Int) {
        placements[index] = group
        if selected == index { selected = nil }
    }

    /// Items fly to their new place, or jump there under Reduce Motion.
    private func move(_ change: () -> Void) {
        withAnimation(reduceMotion ? nil : .spring(duration: Motion.quick), change)
    }

    private func check() {
        guard tray.isEmpty, result == nil else { return }
        let graded = grade(item, placements: placements)
        selected = nil
        result = graded
        onAnswer(graded)
    }
}

#Preview("Light") {
    SortItExerciseView(item: ExercisePreviewData.sortIt) { _ in }
}

#Preview("Dark") {
    SortItExerciseView(item: ExercisePreviewData.sortIt) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    SortItExerciseView(item: ExercisePreviewData.sortIt) { _ in }
        .dynamicTypeSize(.accessibility5)
}

#Preview("Two groups") {
    SortItExerciseView(item: ExercisePreviewData.sortItTwoGroups) { _ in }
}
