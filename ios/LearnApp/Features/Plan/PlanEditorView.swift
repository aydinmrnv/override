import DesignSystem
import Models
import SwiftUI

/// The learner's own edits (docs/19-screens.md, S39b): reorder, take out, and add units, open a
/// unit to choose its lessons, and start over. `PlanBuilder` keeps every unit after what it needs.
struct PlanEditorView: View {
    let onOpen: (String) -> Void
    let onAdd: () -> Void

    @Environment(PlanStore.self) private var planStore: PlanStore?
    @State private var asksToStartOver = false

    var body: some View {
        List {
            Section {
                ForEach(units) { unit in
                    Button { onOpen(unit.id) } label: { PlanEditorRow(unit: unit) }
                        .deleteDisabled(units.count == 1)
                }
                .onMove(perform: move)
                .onDelete(perform: remove)
            } footer: {
                Text("A unit always comes after the ones it builds on. Units you take out move to \"More to learn\", and finished lessons stay finished.")
            }
            .listRowBackground(LearnColor.surface)
            Section {
                Button("Add units", action: onAdd)
                Button("Start over from my answers") { asksToStartOver = true }
            }
            .listRowBackground(LearnColor.surface)
        }
        .scrollContentBackground(.hidden)
        .background(LearnColor.background)
        .navigationTitle("Edit your plan")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
        .confirmationDialog("Start over from your answers?", isPresented: $asksToStartOver, titleVisibility: .visible) {
            Button("Start over", role: .destructive) { planStore?.startOver() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your own changes to the plan are lost. Finished lessons stay finished.")
        }
    }

    private var units: [PlanSummary.PlannedUnit] {
        guard let plan = planStore?.plan else { return [] }
        return PlanSummary(plan: plan, units: AppContent.library.units, lessonsPerDay: 1).units
    }

    private func move(from source: IndexSet, to destination: Int) {
        var ids = units.map(\.id)
        ids.move(fromOffsets: source, toOffset: destination)
        planStore?.apply(PlanChanges(firstUnitIds: ids))
    }

    private func remove(at offsets: IndexSet) {
        let ids = units.map(\.id)
        planStore?.apply(PlanChanges(removeUnitIds: offsets.map { ids[$0] }))
    }
}

private struct PlanEditorRow: View {
    let unit: PlanSummary.PlannedUnit

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(verbatim: unit.title)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
            Group {
                if unit.optionalLessons > 0 {
                    Text("\(unit.lessons) lessons, \(unit.optionalLessons) optional")
                } else {
                    Text("\(unit.lessons) lessons")
                }
            }
            .font(LearnFont.footnote)
            .foregroundStyle(LearnColor.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityHint(Text("Choose its lessons"))
    }
}

/// One unit of the plan: a switch per lesson. Off means optional.
struct PlanUnitEditor: View {
    let unitId: String

    @Environment(PlanStore.self) private var planStore: PlanStore?

    var body: some View {
        List {
            Section {
                ForEach(unit?.lessonIds ?? [], id: \.self) { id in
                    Toggle(isOn: isRequired(id)) {
                        Text(verbatim: AppContent.library.lessons[id]?.title ?? id)
                            .font(LearnFont.body)
                            .foregroundStyle(LearnColor.textPrimary)
                    }
                    // A unit keeps at least one lesson.
                    .disabled(required == [id])
                }
            } footer: {
                Text("Turn off a lesson you already know. It becomes optional, and the unit's checkpoint still covers it.")
            }
            .listRowBackground(LearnColor.surface)
        }
        .scrollContentBackground(.hidden)
        .background(LearnColor.background)
        .navigationTitle(Text(verbatim: unit?.title ?? ""))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var unit: Models.Unit? { AppContent.library.units[unitId] }

    private var required: [String] {
        let optional = planStore?.plan?.optionalLessonIds ?? []
        return (unit?.lessonIds ?? []).filter { !optional.contains($0) }
    }

    private func isRequired(_ id: String) -> Binding<Bool> {
        Binding(
            get: { required.contains(id) },
            set: { isOn in
                planStore?.apply(isOn ? PlanChanges(requiredLessonIds: [id]) : PlanChanges(optionalLessonIds: [id]))
            }
        )
    }
}

/// Previews and the accessibility audit (`-UITestScreen plan-editor`).
struct PlanEditorPreview: View {
    @State private var store = PlanStore.preview()

    var body: some View {
        NavigationStack { PlanEditorView(onOpen: { _ in }, onAdd: {}) }.environment(store)
    }
}

#Preview("Light") { PlanEditorPreview() }

#Preview("Dark") { PlanEditorPreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { PlanEditorPreview().dynamicTypeSize(.accessibility5) }
