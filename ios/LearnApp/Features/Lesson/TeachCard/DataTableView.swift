import DesignSystem
import Models
import SwiftUI

/// A small table of data, shown like a database table: name, column names, rows. Wide tables
/// scroll sideways. VoiceOver reads one row at a time, each cell with its column.
struct DataTableView: View {
    let table: DataTable
    var highlighted: Set<Int> = []

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let name = table.name {
                Label { Text(verbatim: name) } icon: { Image(systemName: "tablecells") }
                    .font(LearnFont.footnote.weight(.semibold))
                    .foregroundStyle(LearnColor.textSecondary)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Table \(name)"))
            }
            ScrollView(.horizontal) {
                Grid(alignment: .leading, horizontalSpacing: Spacing.sm, verticalSpacing: Spacing.xxs) {
                    GridRow {
                        ForEach(table.columns.indices, id: \.self) { column in
                            cell(table.columns[column])
                                .foregroundStyle(LearnColor.textSecondary)
                                .accessibilityHidden(true)
                        }
                    }
                    Divider()
                        .gridCellUnsizedAxes(.horizontal)
                    ForEach(table.rows.indices, id: \.self) { row in
                        GridRow {
                            ForEach(table.columns.indices, id: \.self) { column in
                                cell(table.rows[row][column])
                                    .foregroundStyle(LearnColor.textPrimary)
                                    .fontWeight(highlighted.contains(row) ? .bold : nil)
                                    .underline(highlighted.contains(row))
                                    .accessibilityHidden(column > 0)
                                    .accessibilityLabel(Text(verbatim: spoken(row)))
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

    private func cell(_ text: String) -> some View {
        Text(verbatim: text)
            .font(LearnFont.code)
            .lineLimit(1)
            .fixedSize()
            .padding(.vertical, Spacing.xxs)
    }

    private func spoken(_ row: Int) -> String {
        zip(table.columns, table.rows[row]).map { "\($0) \($1)" }.formatted(.list(type: .and, width: .narrow))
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
