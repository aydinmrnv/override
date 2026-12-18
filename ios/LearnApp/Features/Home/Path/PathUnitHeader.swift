import DesignSystem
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
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.card)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Unit \(unit.number), \(unit.title), \(unit.completed) of \(unit.total) lessons done"))
        .accessibilityAddTraits(.isHeader)
    }
}
