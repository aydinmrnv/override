import DesignSystem
import Models
import SwiftUI

/// Which arrows of a diagram run down the side, and in which lane.
///
/// An arrow between neighboring rows is drawn straight. An arrow that skips a row would pass
/// behind the boxes in between and look like a chain, so it gets a lane in the gutter. Stacked in
/// one column, every box is a row of its own. Arrows that overlap get different lanes.
struct DiagramRoutes {
    let laneCount: Int
    private let lanes: [SystemDesignPayload.Link: Int]
    private let sideBoxes: Set<String>
    private let belowRow: Set<SystemDesignPayload.Link>

    init(_ payload: SystemDesignPayload, isStacked: Bool) {
        let rows = isStacked ? payload.rows.joined().map { [$0] } : payload.rows
        var places: [String: (row: Int, column: Int)] = [:]
        for (row, ids) in rows.enumerated() {
            for (column, id) in ids.enumerated() where places[id] == nil { places[id] = (row, column) }
        }
        var belowRow: Set<SystemDesignPayload.Link> = []
        var spans: [(link: SystemDesignPayload.Link, top: Int, bottom: Int)] = []
        for link in payload.links {
            guard let from = places[link.from], let to = places[link.to] else { continue }
            if abs(from.row - to.row) > 1 {
                spans.append((link, min(from.row, to.row), max(from.row, to.row)))
            } else if from.row == to.row, abs(from.column - to.column) > 1 {
                belowRow.insert(link)
            }
        }
        var laneBottoms: [Int] = []
        var lanes: [SystemDesignPayload.Link: Int] = [:]
        for span in spans.sorted(by: { ($0.top, $0.bottom) < ($1.top, $1.bottom) }) {
            if let free = laneBottoms.firstIndex(where: { $0 < span.top }) {
                laneBottoms[free] = span.bottom
                lanes[span.link] = free
            } else {
                lanes[span.link] = laneBottoms.count
                laneBottoms.append(span.bottom)
            }
        }
        self.lanes = lanes
        self.belowRow = belowRow
        sideBoxes = Set(rows.compactMap(\.last))
        laneCount = laneBottoms.count
    }

    /// `nil` when the arrow doesn't need the gutter.
    func lane(of link: SystemDesignPayload.Link) -> Int? { lanes[link] }

    /// Whether nothing stands between a box and the gutter.
    func isAtTheSide(_ id: String) -> Bool { sideBoxes.contains(id) }

    /// Whether the arrow skips a box of its own row, so it has to pass below the row.
    func runsBelowRow(_ link: SystemDesignPayload.Link) -> Bool { belowRow.contains(link) }

    /// Room for the lanes beside the boxes. One extra step keeps the arrowheads clear.
    static func gutterWidth(lanes: Int) -> CGFloat {
        lanes > 0 ? CGFloat(lanes + 1) * Spacing.xs : 0
    }
}

/// Arrow shapes between two boxes.
enum DiagramArrow {
    /// A straight line between the sides that face each other.
    static func direct(from a: CGRect, to b: CGRect) -> Path {
        let start: CGPoint
        let end: CGPoint
        if b.minY >= a.maxY {
            start = CGPoint(x: a.midX, y: a.maxY)
            end = CGPoint(x: b.midX, y: b.minY)
        } else if a.minY >= b.maxY {
            start = CGPoint(x: a.midX, y: a.minY)
            end = CGPoint(x: b.midX, y: b.maxY)
        } else if b.minX >= a.maxX {
            start = CGPoint(x: a.maxX, y: a.midY)
            end = CGPoint(x: b.minX, y: b.midY)
        } else {
            start = CGPoint(x: a.minX, y: a.midY)
            end = CGPoint(x: b.maxX, y: b.midY)
        }
        return line(through: [start, end])
    }

    /// Along a lane in the gutter. A box at the side is left and entered through its trailing
    /// side, low and high, so the two are told apart. Any other box is left and entered through
    /// the space between the rows.
    static func aroundTheSide(
        from a: CGRect, fromSide: Bool, to b: CGRect, toSide: Bool, laneX: CGFloat, lane: Int
    ) -> Path {
        let direction: CGFloat = b.midY > a.midY ? 1 : -1
        let inset = CGFloat(lane) * Spacing.xxs
        var points: [CGPoint] = []
        if fromSide {
            let y = a.maxY - a.height / 4
            points += [CGPoint(x: a.maxX, y: y), CGPoint(x: laneX, y: y)]
        } else {
            // Beside the middle, where the straight arrows leave.
            let x = a.midX + a.width / 4
            let edge = direction > 0 ? a.maxY : a.minY
            let y = edge + direction * (Spacing.xs + inset)
            points += [CGPoint(x: x, y: edge), CGPoint(x: x, y: y), CGPoint(x: laneX, y: y)]
        }
        if toSide {
            let y = b.minY + b.height / 4
            points += [CGPoint(x: laneX, y: y), CGPoint(x: b.maxX, y: y)]
        } else {
            let x = b.midX + b.width / 4
            let edge = direction > 0 ? b.minY : b.maxY
            // Leaves room for the arrowhead.
            let y = edge - direction * (Spacing.xs + Spacing.xxs + inset)
            points += [CGPoint(x: laneX, y: y), CGPoint(x: x, y: y), CGPoint(x: x, y: edge)]
        }
        return line(through: points)
    }

    /// Between two boxes of one row, below the boxes in between.
    static func belowRow(from a: CGRect, to b: CGRect) -> Path {
        let y = max(a.maxY, b.maxY) + Spacing.xs + Spacing.xxs
        return line(through: [
            CGPoint(x: a.midX, y: a.maxY), CGPoint(x: a.midX, y: y),
            CGPoint(x: b.midX, y: y), CGPoint(x: b.midX, y: b.maxY),
        ])
    }

    /// The line with an arrowhead at its last point.
    private static func line(through points: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(points)
        guard let end = points.last, let before = points.dropLast().last else { return path }
        let angle = atan2(end.y - before.y, end.x - before.x)
        for side in [-1.0, 1.0] {
            let turned = angle + .pi + side * .pi / 6
            path.move(to: end)
            path.addLine(to: CGPoint(x: end.x + Spacing.xs * cos(turned), y: end.y + Spacing.xs * sin(turned)))
        }
        return path
    }
}
