import DesignSystem
import Models
import SwiftUI

/// "Unit 3", the unit title, and progress ("2 of 6") above the unit's nodes (S8). A header
/// for VoiceOver, so the rotor can move unit by unit.
struct PathUnitHeader: View {
    let unit: PathModel.UnitSection

    var body: some View {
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
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.card)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isHeader)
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
