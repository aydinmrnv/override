import DesignSystem
import Models
import SwiftUI

/// Which arrows of a stacked diagram run down the side, and in which lane.
///
/// In one column, an arrow between neighbors is drawn straight. Any other arrow would pass
/// behind the boxes in between and look like a chain, so it gets a lane in the gutter. Arrows
/// that overlap get different lanes.
struct DiagramRoutes {
    let laneCount: Int
    private let lanes: [SystemDesignPayload.Link: Int]

    init(_ payload: SystemDesignPayload) {
        let order = Dictionary(payload.rows.joined().enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        let spans = payload.links.compactMap { link -> (link: SystemDesignPayload.Link, top: Int, bottom: Int)? in
            guard let from = order[link.from], let to = order[link.to], abs(from - to) > 1 else { return nil }
            return (link, min(from, to), max(from, to))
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
        laneCount = laneBottoms.count
    }

    /// `nil` when the arrow joins neighbors and is drawn straight.
    func lane(of link: SystemDesignPayload.Link) -> Int? { lanes[link] }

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

    /// Out of the trailing side, along the lane, and back in. Arrows leave low and arrive high,
    /// so the two are told apart on a box that has both.
    static func aroundTheSide(from a: CGRect, to b: CGRect, laneX: CGFloat) -> Path {
        let leaveY = a.maxY - a.height / 4
        let arriveY = b.minY + b.height / 4
        return line(through: [
            CGPoint(x: a.maxX, y: leaveY),
            CGPoint(x: laneX, y: leaveY),
            CGPoint(x: laneX, y: arriveY),
            CGPoint(x: b.maxX, y: arriveY),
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
