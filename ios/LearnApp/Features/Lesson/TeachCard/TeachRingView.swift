import DesignSystem
import SwiftUI

/// Steps that start over after the last one, in a ring that runs clockwise. For the dark stage.
struct TeachRingView: View {
    let items: [String]
    let active: Int?

    var body: some View {
        RingLayout {
            ForEach(items.indices, id: \.self) { item($0) }
        }
        .background {
            RingArrows(count: items.count)
                .stroke(LearnColor.textSecondary, style: StrokeStyle(
                    lineWidth: OptionCardMetrics.emphasisBorderWidth, lineCap: .round, lineJoin: .round
                ))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Repeats", comment: "VoiceOver: a ring of steps on a teach card. After the last step it starts again."))
    }

    private func item(_ index: Int) -> some View {
        let isActive = index == active
        let shape = RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
        return Text(verbatim: items[index])
            .font(LearnFont.footnote.weight(.semibold))
            .foregroundStyle(LearnColor.textPrimary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(Spacing.xs)
            .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget, maxHeight: .infinity)
            .background(LearnColor.stagePanel, in: shape)
            .overlay(shape.strokeBorder(
                isActive ? LearnColor.stageMark : LearnColor.stageLine,
                lineWidth: isActive ? OptionCardMetrics.emphasisBorderWidth : Size.borderWidth
            ))
            .accessibilityLabel(isActive ? Text("Highlighted: \(items[index])") : Text(verbatim: items[index]))
    }
}

/// Where the steps are: on an ellipse, the first at the top, then clockwise.
nonisolated enum RingGeometry {
    static let itemWidth: CGFloat = 96
    static let verticalRadius: CGFloat = 96

    static func point(_ position: Double, of count: Int, in rect: CGRect) -> CGPoint {
        let angle = 2 * Double.pi * position / Double(count) - .pi / 2
        return CGPoint(
            x: rect.midX + max(rect.width - itemWidth, 0) / 2 * cos(angle),
            y: rect.midY + verticalRadius * sin(angle)
        )
    }
}

private nonisolated struct RingLayout: Layout {
    private let item = ProposedViewSize(width: RingGeometry.itemWidth, height: nil)

    private func tallest(_ subviews: Subviews) -> CGFloat {
        subviews.map { $0.sizeThatFits(item).height }.max() ?? 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.replacingUnspecifiedDimensions().width, height: 2 * RingGeometry.verticalRadius + tallest(subviews))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let equal = ProposedViewSize(width: RingGeometry.itemWidth, height: tallest(subviews))
        for (index, subview) in subviews.enumerated() {
            subview.place(at: RingGeometry.point(Double(index), of: subviews.count, in: bounds), anchor: .center, proposal: equal)
        }
    }
}

/// The ring behind the steps, with an arrowhead halfway between each step and the next.
private nonisolated struct RingArrows: Shape {
    let count: Int

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = RingGeometry.point(0, of: count, in: rect)
        let width = max(rect.width - RingGeometry.itemWidth, 0)
        path.addEllipse(in: CGRect(x: center.x - width / 2, y: center.y, width: width, height: 2 * RingGeometry.verticalRadius))
        for index in 0..<count {
            let tip = RingGeometry.point(Double(index) + 0.5, of: count, in: rect)
            let before = RingGeometry.point(Double(index) + 0.45, of: count, in: rect)
            let direction = atan2(tip.y - before.y, tip.x - before.x)
            for side in [-0.75, 0.75] {
                path.move(to: tip)
                path.addLine(to: CGPoint(
                    x: tip.x - Spacing.xs * cos(direction + side),
                    y: tip.y - Spacing.xs * sin(direction + side)
                ))
            }
        }
        return path
    }
}

#Preview("Three steps") {
    TeachRingView(items: ["Read the code", "Make a change", "Run a check"], active: 0).stageCard().padding()
}

#Preview("Five steps, dark") {
    TeachRingView(items: ["Pick 20 at random", "Read them", "Save failures as cases", "Improve", "Run all cases"], active: nil)
        .stageCard().padding()
        .preferredColorScheme(.dark)
}
