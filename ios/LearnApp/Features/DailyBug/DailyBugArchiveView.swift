import Brand
import DesignSystem
import Models
import SwiftUI

/// "Past puzzles" on the Daily tab (S34): paid learners see the last 7 and "See all"; free
/// learners see one locked row that opens the paywall.
struct DailyBugPastSection: View {
    let isPaid: Bool
    let onLocked: () -> Void
    let onPlay: (DailyCatchSlot) -> Void

    @Environment(DailyCatchStore.self) private var store: DailyCatchStore?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Past puzzles")
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if isPaid {
                let slots = store?.pastSlots(limit: 7) ?? []
                if slots.isEmpty {
                    Text("Past puzzles show up here from tomorrow.")
                        .font(LearnFont.callout)
                        .foregroundStyle(LearnColor.textSecondary)
                } else {
                    ForEach(slots, id: \.day) { slot in
                        DailyBugArchiveRow(slot: slot, result: store?.result(for: slot.day)) { onPlay(slot) }
                    }
                    NavigationLink(value: DailyBugArchiveRoute()) {
                        Text("See all")
                            .font(LearnFont.body)
                            .frame(minHeight: Size.minTouchTarget)
                    }
                }
            } else {
                Button(action: onLocked) {
                    Label("The archive is part of \(Brand.appName) \(Brand.paidPlanName).", systemImage: "lock.fill")
                        .font(LearnFont.body)
                        .foregroundStyle(LearnColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget, alignment: .leading)
                        .padding(.horizontal, Spacing.card)
                        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// One past puzzle: "#41", the date, and the learner's result.
struct DailyBugArchiveRow: View {
    let slot: DailyCatchSlot
    let result: DailyCatchResult?
    let onPlay: () -> Void

    var body: some View {
        Button(action: onPlay) {
            HStack(spacing: Spacing.sm) {
                Text(verbatim: "#\(slot.number)")
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
                    .monospacedDigit()
                Text(slot.day.date, format: .dateTime.month(.abbreviated).day())
                    .font(LearnFont.body)
                    .foregroundStyle(LearnColor.textSecondary)
                Spacer(minLength: Spacing.xs)
                resultText
                    .font(LearnFont.body)
                    .foregroundStyle(LearnColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget)
            .padding(.horizontal, Spacing.card)
            .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private var resultText: Text {
        guard let result else { return Text("Not played") }
        if result.solved, let timeMs = result.timeMs { return Text(verbatim: DailyCatchFormat.time(ms: timeMs)) }
        return Text("Got away")
    }
}

/// Every past puzzle (S37, paid), grouped by month. Tapping plays it untimed.
struct DailyBugArchiveView: View {
    let onPlay: (DailyCatchSlot) -> Void

    @Environment(DailyCatchStore.self) private var store: DailyCatchStore?

    var body: some View {
        let slots = store?.pastSlots() ?? []
        List {
            if slots.isEmpty {
                PlaceholderContent(
                    systemImage: "calendar",
                    title: Text("No past puzzles yet"),
                    message: Text("Past puzzles show up here from tomorrow.")
                )
                .listRowBackground(Color.clear)
            }
            ForEach(months(slots), id: \.key) { month in
                Section {
                    ForEach(month.slots, id: \.day) { slot in
                        DailyBugArchiveRow(slot: slot, result: store?.result(for: slot.day)) { onPlay(slot) }
                            .listRowInsets(EdgeInsets(top: Spacing.xxs, leading: Spacing.screen, bottom: Spacing.xxs, trailing: Spacing.screen))
                            .listRowBackground(Color.clear)
                    }
                } header: {
                    Text(month.title, format: .dateTime.month(.wide).year())
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(LearnColor.background)
        .navigationTitle("Past puzzles")
    }

    private struct Month {
        let key: String
        let title: Date
        let slots: [DailyCatchSlot]
    }

    private func months(_ slots: [DailyCatchSlot]) -> [Month] {
        var order: [String] = []
        var groups: [String: [DailyCatchSlot]] = [:]
        for slot in slots {
            let key = slot.day.monthKey
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(slot)
        }
        return order.compactMap { key in
            guard let first = groups[key]?.first else { return nil }
            return Month(key: key, title: first.day.date, slots: groups[key] ?? [])
        }
    }
}

#Preview("Archive") {
    NavigationStack {
        DailyBugArchiveView { _ in }
    }
    .environment(DailyCatchStore(defaults: UserDefaults()))
}
