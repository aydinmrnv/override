import SwiftUI

/// Places the cells of a table in columns that share the width by need: a long column wraps
/// before a short one loses anything, and no word is ever cut.
///
/// The first `columns` subviews only measure each column's longest word and stay invisible. The
/// cells follow, row by row. With no width proposed it takes the narrowest width that fits every
/// word, so `ViewThatFits` can tell whether the table fits.
nonisolated struct DataTableLayout: Layout {
    let columns: Int

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let widths = widths(available: proposal.width, subviews: subviews)
        return CGSize(width: widths.reduce(0, +), height: heights(widths: widths, subviews: subviews).reduce(0, +))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for measure in subviews.prefix(columns) { measure.place(at: bounds.origin, proposal: .unspecified) }
        let widths = widths(available: bounds.width, subviews: subviews)
        let cells = subviews.dropFirst(columns)
        var y = bounds.minY
        for (row, height) in heights(widths: widths, subviews: subviews).enumerated() {
            var x = bounds.minX
            for (column, width) in widths.enumerated() {
                cells[cells.startIndex + row * columns + column]
                    .place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: width, height: height))
                x += width
            }
            y += height
        }
    }

    private func widths(available: CGFloat?, subviews: Subviews) -> [CGFloat] {
        let words = subviews.prefix(columns).map { $0.sizeThatFits(.unspecified).width.rounded(.up) }
        guard let available else { return words }
        var full = words
        for (index, cell) in subviews.dropFirst(columns).enumerated() {
            full[index % columns] = max(full[index % columns], cell.sizeThatFits(.unspecified).width.rounded(.up))
        }
        return Self.widths(full: full, words: words, available: available)
    }

    private func heights(widths: [CGFloat], subviews: Subviews) -> [CGFloat] {
        let cells = Array(subviews.dropFirst(columns))
        return stride(from: 0, to: cells.count, by: columns).map { start in
            zip(cells[start..<min(start + columns, cells.count)], widths)
                .map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }.max() ?? 0
        }
    }

    /// - Parameters:
    ///   - full: The width of each column with every cell on one line.
    ///   - words: The width of its longest word. No column gets less, even when they don't fit.
    static func widths(full: [CGFloat], words: [CGFloat], available: CGFloat) -> [CGFloat] {
        let needed = full.reduce(0, +)
        let least = words.reduce(0, +)
        if needed <= available { return full }
        if least >= available { return words }
        let share = (available - least) / (needed - least)
        return zip(full, words).map { $1 + ($0 - $1) * share }
    }
}
