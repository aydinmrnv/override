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
            ScrollView(isStacked ? [] : .horizontal) {
                // One layout that changes, so each cell stays the same view at every text size.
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
                        if row == 0 || isStacked {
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
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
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

    private var isStacked: Bool { dynamicTypeSize.isAccessibilitySize }

    private var layout: AnyLayout {
        isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xxs))
            : AnyLayout(GridLayout(alignment: .leading, horizontalSpacing: Spacing.sm, verticalSpacing: Spacing.xxs))
    }

    private func valueCell(row: Int, column: Int) -> some View {
        let value = table.rows[row][column]
        let named = "\(table.columns[column]): \(value)"
        return cell(isStacked ? named : value)
            .foregroundStyle(LearnColor.textPrimary)
            .fontWeight(highlighted.contains(row) ? .bold : nil)
            .underline(highlighted.contains(row))
            .accessibilityLabel(Text(verbatim: named))
    }

    private func cell(_ text: String) -> some View {
        Text(verbatim: text)
            .font(LearnFont.code)
            .lineLimit(isStacked ? nil : 1)
            .fixedSize(horizontal: !isStacked, vertical: true)
            .padding(.vertical, Spacing.xxs)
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
