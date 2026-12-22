import DesignSystem
import Models
import SwiftUI

/// A small table of data, shown like a database table: name, column names, rows. Long cells wrap,
/// so every column is in view. It scrolls sideways only when the words alone don't fit. At accessibility text sizes each row becomes a list of "column: value"
/// lines, so nothing is cut off. VoiceOver reads each cell with its column.
struct DataTableView: View {
    let table: DataTable
    var highlighted: Set<Int> = []
    /// Data is set in code type. A comparison in words isn't.
    var isCode = true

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
            if isStacked {
                list
            } else {
                ViewThatFits(in: .horizontal) {
                    grid
                    ScrollView(.horizontal) { grid }
                }
            }
            if table.rows.isEmpty {
                Text("No rows")
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
            }
        }
        .learnCard()
    }

    private var isStacked: Bool { dynamicTypeSize.isAccessibilitySize }

    // MARK: Grid

    private var grid: some View {
        DataTableLayout(columns: table.columns.count) {
            ForEach(table.columns.indices, id: \.self) { longestWord($0) }
            ForEach(table.columns.indices, id: \.self) { column in
                gridCell(table.columns[column])
                    .foregroundStyle(LearnColor.textSecondary)
                    .accessibilityLabel(Text(verbatim: table.columns[column]))
                    .overlay(alignment: .bottom) {
                        if !table.rows.isEmpty { Divider() }
                    }
            }
            ForEach(table.rows.indices, id: \.self) { row in
                ForEach(table.columns.indices, id: \.self) { column in
                    valueCell(gridCell(table.rows[row][column]), row: row, column: column)
                }
            }
        }
    }

    private func gridCell(_ text: String) -> some View {
        cell(text)
            // Fills its column and row, so a highlighted row is one unbroken band.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Every word of a column on its own line, never drawn: as wide as the column has to be.
    private func longestWord(_ column: Int) -> some View {
        let texts = [table.columns[column]] + table.rows.map { $0[column] }
        let words = Set(texts.flatMap { SoftBreaks.adding(to: $0).split(whereSeparator: SoftBreaks.isBreak).map(String.init) })
        return VStack(spacing: 0) {
            ForEach(words.sorted(), id: \.self) { word in
                cell(word)
                    .fontWeight(highlighted.isEmpty ? nil : .bold)
            }
        }
        .fixedSize()
        .hidden()
        .accessibilityHidden(true)
    }

    // MARK: List

    private var list: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            ForEach(table.rows.indices, id: \.self) { row in
                // Rows have no column names above them, so the first needs a line only under a name.
                if row > 0 || table.name != nil { Divider() }
                // An empty cell has nothing to say without its column above it.
                ForEach(table.columns.indices.filter { !table.rows[row][$0].isEmpty }, id: \.self) { column in
                    valueCell(
                        cell(named(row: row, column: column)).frame(maxWidth: .infinity, alignment: .leading),
                        row: row, column: column
                    )
                }
            }
        }
    }

    // MARK: Cells

    /// "city: Oslo", or "Fits? yes". A column without a name is only its value.
    private func named(row: Int, column: Int) -> String {
        let name = table.columns[column]
        let value = table.rows[row][column]
        if name.isEmpty { return value }
        return name.hasSuffix("?") ? "\(name) \(value)" : "\(name): \(value)"
    }

    private func valueCell(_ cell: some View, row: Int, column: Int) -> some View {
        let named = named(row: row, column: column)
        return cell
            .foregroundStyle(LearnColor.textPrimary)
            .fontWeight(highlighted.contains(row) ? .bold : nil)
            .background(rowFill(row), in: cellShape(column))
            .accessibilityLabel(highlighted.contains(row) ? Text("Highlighted: \(named)") : Text(verbatim: named))
    }

    private func cell(_ text: String) -> some View {
        Text(verbatim: SoftBreaks.adding(to: text))
            .font(isCode ? LearnFont.code : LearnFont.callout)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, Spacing.xxs)
            .padding(.horizontal, Spacing.xs)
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

#Preview("Long cells") {
    DataTableView(
        table: DataTable(
            columns: ["Limit", "Example", "Answer"],
            rows: [["How often", "5 codes an hour", "429, too many requests"], ["How big", "photo up to 5 MB", "413, too large"]]
        ),
        highlighted: [1], isCode: false
    )
    .padding()
}

#Preview("Dark, largest type") {
    DataTableView(table: DataTable(columns: ["id", "city", "total"], rows: [["1", "Oslo", "40"], ["2", "Rome", "15"]]))
        .padding()
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
