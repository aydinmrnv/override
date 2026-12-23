import DesignSystem
import Models
import SwiftUI

/// The optional note on the plan page: the learner says something in their own words, and the AI
/// adjusts the plan a little. What changed is listed by the app, from the changes it applied.
struct PlanNoteView: View {
    private enum Phase: Equatable {
        case writing
        case sending
        case done(PlanChanges)
        case failed
    }

    @Environment(PlanStore.self) private var planStore: PlanStore?
    @State private var note = ""
    @State private var phase = Phase.writing

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Anything else we should know?")
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            CappedTextEditor(
                text: $note,
                placeholder: "I know React, but databases scare me.",
                maxCharacters: PlanStore.maxNoteCharacters,
                counterFrom: PlanStore.maxNoteCharacters - 50,
                accessibilityLabel: Text("Anything else we should know?"),
                isDisabled: phase == .sending
            )
            switch phase {
            case .writing:
                EmptyView()
            case .sending:
                ProgressView { Text("Adjusting your plan...") }
                    .frame(maxWidth: .infinity)
            case .done(let changes):
                PlanChangeList(changes: changes)
            case .failed:
                Text("That didn't work. Your plan is saved as it is, and you can try again.")
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            SecondaryButton("Adjust my plan") { send() }
                .disabled(phase == .sending || note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private func send() {
        guard let planStore else { return }
        phase = .sending
        Task {
            do {
                let changes = try await planStore.adjust(note: note)
                phase = .done(changes)
                note = ""
            } catch {
                phase = .failed
            }
        }
    }
}

/// What the AI changed, in the app's own words.
struct PlanChangeList: View {
    let changes: PlanChanges

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: Spacing.xs) {
                AIBadge().accessibilityHidden(true)
                Group {
                    if changes.isEmpty {
                        Text("Your plan already fits, so nothing changed.")
                    } else {
                        Text("The AI changed your plan:")
                    }
                }
                .font(LearnFont.callout.weight(.semibold))
            }
            PlanChangeLines(changes: changes)
        }
        .foregroundStyle(LearnColor.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// One line per change, with unit and lesson titles.
struct PlanChangeLines: View {
    let changes: PlanChanges
    /// False for a proposal the learner has not applied: the lines then say what would change.
    var isDone = true

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                line
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var lines: [Text] {
        let library = AppContent.library
        func units(_ ids: [String]) -> [String] { ids.compactMap { library.units[$0]?.title } }
        func lessons(_ ids: [String]) -> [String] { ids.compactMap { library.lessons[$0]?.title } }
        guard isDone else {
            return units(changes.addUnitIds).map { Text("Add: \($0)") }
                + units(changes.removeUnitIds).map { Text("Take out: \($0)") }
                + units(changes.firstUnitIds).map { Text("Move up: \($0)") }
                + lessons(changes.optionalLessonIds).map { Text("Make optional: \($0)") }
                + lessons(changes.requiredLessonIds).map { Text("Make required: \($0)") }
        }
        return units(changes.addUnitIds).map { Text("Added: \($0)") }
            + units(changes.removeUnitIds).map { Text("Taken out: \($0)") }
            + units(changes.firstUnitIds).map { Text("Moved up: \($0)") }
            + lessons(changes.optionalLessonIds).map { Text("Now optional: \($0)") }
            + lessons(changes.requiredLessonIds).map { Text("No longer optional: \($0)") }
    }
}

#Preview("Light") {
    ScrollView { PlanNoteView().padding(Spacing.screen) }.environment(PlanStore())
}

#Preview("Changes, dark") {
    PlanChangeList(changes: PlanChanges(addUnitIds: ["s07"], firstUnitIds: ["s05"]))
        .padding(Spacing.screen)
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    ScrollView { PlanNoteView().padding(Spacing.screen) }.environment(PlanStore()).dynamicTypeSize(.accessibility5)
}
