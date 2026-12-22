import DesignSystem
import Models
import SwiftUI

/// A small table of data, shown like a database table: name, column names, rows. Wide tables
/// scroll sideways. At accessibility text sizes each row becomes a list of "column: value"
/// lines, so nothing is cut off. VoiceOver reads each cell with its column.
struct DataTableView: View {
    let table: DataTable
    var highlighted: Set<Int> = []

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let name = table.name {
                HStack(spacing: Spacing.xxs) {
                    Image(systemName: "tablecells")
                        .accessibilityHidden(true)
                    Text("Table \(name)")
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(LearnFont.footnote.weight(.semibold))
                .foregroundStyle(LearnColor.textSecondary)
            }
            // Only the grid scrolls. A scroll view without axes gave the stacked rows no height,
            // so they were invisible.
            if isStacked {
                rows
            } else {
                ScrollView(.horizontal) { rows }
                    .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            }
            if table.rows.isEmpty {
                Text("No rows")
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
            }
        }
        .padding(Spacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
    }

    private var rows: some View {
        layout {
            if !isStacked {
                GridRow {
                    ForEach(table.columns.indices, id: \.self) { column in
                        cell(table.columns[column])
                            .foregroundStyle(LearnColor.textSecondary)
                    }
                }
            }
            ForEach(table.rows.indices, id: \.self) { row in
                // Stacked rows have no column names above them, so the first needs a line only under a name.
                if isStacked ? row > 0 || table.name != nil : row == 0 {
                    Divider()
                        .gridCellUnsizedAxes(.horizontal)
                }
                GridRow {
                    ForEach(table.columns.indices, id: \.self) { column in
                        valueCell(row: row, column: column)
                    }
                }
            }
        }
    }

    private var isStacked: Bool { dynamicTypeSize.isAccessibilitySize }

    private var layout: AnyLayout {
        isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xxs))
            : AnyLayout(GridLayout(alignment: .leading, horizontalSpacing: 0, verticalSpacing: Spacing.xxs))
    }

    private func valueCell(row: Int, column: Int) -> some View {
        let value = table.rows[row][column]
        let named = "\(table.columns[column]): \(value)"
        return cell(isStacked ? named : value)
            .foregroundStyle(LearnColor.textPrimary)
            .fontWeight(highlighted.contains(row) ? .bold : nil)
            .background(rowFill(row), in: cellShape(column))
            .accessibilityLabel(highlighted.contains(row) ? Text("Highlighted: \(named)") : Text(verbatim: named))
    }

    private func cell(_ text: String) -> some View {
        Text(verbatim: text)
            .font(LearnFont.code)
            .lineLimit(isStacked ? nil : 1)
            .fixedSize(horizontal: !isStacked, vertical: true)
            .padding(.vertical, Spacing.xxs)
            .padding(.horizontal, Spacing.xs)
            // Fills its column, so a highlighted row is one unbroken band.
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The same soft fill `CodeBlock` gives a highlighted line.
    private func rowFill(_ row: Int) -> Color {
        LearnColor.accent.opacity(highlighted.contains(row) ? CodeBlockMetrics.rowTintOpacity : 0)
    }

    /// Rounds only the outer corners of a row. Stacked cells are each their own band.
    private func cellShape(_ column: Int) -> UnevenRoundedRectangle {
        let leading = isStacked || column == 0 ? Radius.small : 0
        let trailing = isStacked || column == table.columns.count - 1 ? Radius.small : 0
        return UnevenRoundedRectangle(
            topLeadingRadius: leading, bottomLeadingRadius: leading,
            bottomTrailingRadius: trailing, topTrailingRadius: trailing, style: .continuous
        )
    }
}

#Preview("Table") {
    DataTableView(
        table: DataTable(name: "orders", columns: ["id", "city", "total"], rows: [["1", "Oslo", "40"], ["2", "Rome", "15"]]),
        highlighted: [0]
    )
    .padding()
}

#Preview("Dark, largest type") {
    DataTableView(table: DataTable(columns: ["id", "city", "total"], rows: [["1", "Oslo", "40"], ["2", "Rome", "15"]]))
        .padding()
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
