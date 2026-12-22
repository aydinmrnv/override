import DesignSystem
import Models
import SwiftUI

/// "Unit 3", the unit title, and progress ("2 of 6") above the unit's nodes (S8). A header
/// for VoiceOver, so the rotor can move unit by unit. "Guides" lists the published guides the
/// unit is built on. A unit under "More to learn" also has a button that shows its lessons.
struct PathUnitHeader: View {
    let unit: PathModel.UnitSection
    /// Whether the unit's lessons show, or nil when they always do.
    var isExpanded: Bool?

    @Environment(PathActions.self) private var actions: PathActions?
    @State private var showsGuides = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text("Unit \(unit.number)")
                    .font(LearnFont.caption)
                    .foregroundStyle(LearnColor.textSecondary)
                Text(verbatim: unit.title)
                    .font(LearnFont.title)
                    .foregroundStyle(LearnColor.textPrimary)
                Text("\(unit.completed) of \(unit.total)")
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
                if let tag = earlyAccessTag {
                    tag
                        .font(LearnFont.caption)
                        .foregroundStyle(LearnColor.accent)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .accessibilityAddTraits(.isHeader)
            if let isExpanded { lessonsButton(isExpanded: isExpanded) }
            if !unit.guides.isEmpty, isExpanded != false {
                guidesButton
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.card)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .sheet(isPresented: $showsGuides) {
            UnitGuidesView(title: unit.title, guides: unit.guides)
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

    private var accessibilityText: Text {
        let base = Text("Unit \(unit.number), \(unit.title), \(unit.completed) of \(unit.total) lessons done")
        guard let tag = earlyAccessTag else { return base }
        return Text("\(base), \(tag)")
    }

    /// "Early access" (paid) or "Free on {date}" (free), docs/19-screens.md S8 states.
    private var earlyAccessTag: Text? {
        switch unit.earlyAccess {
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
