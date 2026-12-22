import DesignSystem
import Models
import SwiftUI

/// "Unit 3", the unit title, and progress ("2 of 6 lessons" and a ring) above the unit's nodes
/// (S8). A header for VoiceOver, so the rotor can move unit by unit. "Guides" lists the
/// published guides the unit is built on. A unit under "More to learn" also has a button that
/// shows its lessons.
struct PathUnitHeader: View {
    let unit: PathModel.UnitSection
    /// Whether the unit's lessons show, or nil when they always do.
    var isExpanded: Bool?

    @Environment(PathActions.self) private var actions: PathActions?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsGuides = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            HStack(spacing: Spacing.sm) {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text("Unit \(unit.number)")
                        .font(LearnFont.footnote.weight(.semibold))
                        .foregroundStyle(LearnColor.textSecondary)
                    Text(verbatim: unit.title)
                        .font(LearnFont.title)
                        .foregroundStyle(LearnColor.textPrimary)
                    Text("\(unit.completed) of \(unit.total) lessons")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                        .contentTransition(reduceMotion ? .identity : .numericText(value: Double(unit.completed)))
                    if let tag = unit.earlyAccessTag {
                        tag
                            .font(LearnFont.footnote)
                            .foregroundStyle(LearnColor.accent)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                ring
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(unit.spokenTitle)
            .accessibilityAddTraits(.isHeader)
            if let isExpanded { lessonsButton(isExpanded: isExpanded) }
            if !unit.guides.isEmpty, isExpanded != false {
                guidesButton
            }
        }
        .padding(.top, Spacing.md)
        .padding(.bottom, Spacing.xs)
        .sheet(isPresented: $showsGuides) {
            UnitGuidesView(title: unit.title, guides: unit.guides)
        }
    }

    /// A finished unit shows a check mark instead, so it never relies on color alone.
    @ViewBuilder
    private var ring: some View {
        if unit.total > 0, unit.completed >= unit.total {
            Image(systemName: "checkmark.circle.fill")
                .font(LearnFont.title)
                .foregroundStyle(LearnColor.accent)
        } else {
            ProgressRing(done: unit.completed, total: unit.total, size: Size.smallRing, lineWidth: Size.smallRingLine)
        }
    }

    private func lessonsButton(isExpanded: Bool) -> some View {
        Button {
            actions?.onToggleUnit(unit.id)
        } label: {
            Label {
                isExpanded ? Text("Hide lessons") : Text("Show lessons")
            } icon: {
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
            }
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.accent)
                .frame(minHeight: Size.minTouchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isExpanded ? Text("Hide lessons of unit \(unit.number)") : Text("Show lessons of unit \(unit.number)"))
    }

    private var guidesButton: some View {
        Button {
            showsGuides = true
        } label: {
            Label("Guides", systemImage: "book")
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.accent)
                .frame(minHeight: Size.minTouchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Guides for unit \(unit.number)"))
    }
}

extension PathModel.UnitSection {
    /// What VoiceOver reads for the unit's title and progress.
    var spokenTitle: Text {
        let base = Text("Unit \(number), \(title), \(completed) of \(total) lessons done")
        guard let tag = earlyAccessTag else { return base }
        return Text("\(base), \(tag)")
    }

    /// "Early access" (paid) or "Free on {date}" (free), docs/19-screens.md S8 states.
    var earlyAccessTag: Text? {
        switch earlyAccess {
        case .open:
            Text("Early access")
        case .lockedUntil(let day):
            if let date = Models.Unit.date(fromDay: day) {
                Text("Free on \(date.formatted(.dateTime.month(.wide).day()))")
            } else {
                Text("Early access")
            }
        case nil:
            nil
        }
    }
}
