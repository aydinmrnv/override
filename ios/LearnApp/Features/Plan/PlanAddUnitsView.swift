import DesignSystem
import Models
import SwiftUI

/// Every unit outside the plan, by topic. A tap adds one, with the units it builds on.
struct PlanAddUnitsView: View {
    @Environment(PlanStore.self) private var planStore: PlanStore?
    /// What the last tap added.
    @State private var added: PlanChanges?

    var body: some View {
        List {
            if let added {
                Section {
                    PlanChangeLines(changes: added)
                }
                .listRowBackground(LearnColor.surface)
            }
            ForEach(PlanTopic.allCases, id: \.self) { topic in
                let left = unitsLeft(in: topic)
                if !left.isEmpty {
                    Section {
                        ForEach(left, id: \.id) { unit in
                            Button { add(unit) } label: {
                                Label {
                                    Text(verbatim: unit.title)
                                        .font(LearnFont.body)
                                        .foregroundStyle(LearnColor.textPrimary)
                                } icon: {
                                    Image(systemName: "plus.circle")
                                        .foregroundStyle(LearnColor.accent)
                                }
                                .frame(minHeight: Size.minTouchTarget)
                            }
                            .accessibilityLabel(Text("Add \(unit.title)"))
                        }
                    } header: {
                        topic.name
                    }
                    .listRowBackground(LearnColor.surface)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(LearnColor.background)
        .navigationTitle("Add units")
        .navigationBarTitleDisplayMode(.inline)
        .haptic(.selection, trigger: added)
    }

    private func unitsLeft(in topic: PlanTopic) -> [Models.Unit] {
        guard let planStore, let plan = planStore.plan else { return [] }
        return AppContent.library.units.values
            .filter { planStore.topics[$0.id] == topic && !plan.contains(unitId: $0.id) }
            .sorted(by: Models.Unit.comesBefore)
    }

    private func add(_ unit: Models.Unit) {
        added = planStore?.apply(PlanChanges(addUnitIds: [unit.id]))
    }
}

private struct PlanAddUnitsPreview: View {
    @State private var store = PlanStore.preview()

    var body: some View {
        NavigationStack { PlanAddUnitsView() }.environment(store)
    }
}

#Preview("Light") { PlanAddUnitsPreview() }

#Preview("Dark") { PlanAddUnitsPreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { PlanAddUnitsPreview().dynamicTypeSize(.accessibility5) }
