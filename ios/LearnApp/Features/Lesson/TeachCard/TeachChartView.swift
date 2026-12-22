import DesignSystem
import Models
import SwiftUI

/// Numbers as a picture: bars to compare, a line for growth, or the parts of a whole. Under it
/// is always where the numbers come from. The highlighted bar, part, or line wears the accent
/// and the rest stay gray, so color is never the only label.
struct TeachChartView: View {
    let chart: TeachChart
    var highlighted: Set<Int> = []

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(verbatim: chart.title)
                .font(LearnFont.footnote.weight(.semibold))
                .foregroundStyle(LearnColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            switch chart.kind {
            case .bar, .parts:
                bars
            case .line where dynamicTypeSize.isAccessibilitySize:
                valueList
            case .line:
                TeachLineChart(chart: chart, highlighted: highlighted)
            }
            basis
        }
        .padding(Spacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.large, style: .continuous))
    }

    // MARK: Bars and parts

    private var bars: some View {
        let bars = TeachBar.bars(for: chart)
        return VStack(alignment: .leading, spacing: Spacing.sm) {
            ForEach(bars.indices, id: \.self) { index in
                let isMarked = highlighted.contains(index)
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    rowText(label: bars[index].label, value: bars[index].text, isMarked: isMarked)
                    TeachBarShape(start: bars[index].start, length: bars[index].length)
                        .fill(isMarked || highlighted.isEmpty ? LearnColor.accent : LearnColor.textTertiary)
                        .background {
                            // The whole that the parts add up to.
                            if chart.kind == .parts {
                                RoundedRectangle(cornerRadius: Spacing.xxs, style: .continuous).fill(LearnColor.border)
                            }
                        }
                        .frame(height: Spacing.sm)
                }
                .frame(minHeight: Size.minTouchTarget)
                .modifier(SpokenRow(text: "\(bars[index].label): \(bars[index].text)", isMarked: isMarked))
            }
        }
    }

    /// The label and its value side by side, or stacked when they don't fit.
    private func rowText(label: String, value: String, isMarked: Bool) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.xs) {
                Text(verbatim: label).lineLimit(1)
                Spacer(minLength: Spacing.xs)
                Text(verbatim: value).lineLimit(1).monospacedDigit()
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: label)
                Text(verbatim: value).monospacedDigit()
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(LearnFont.callout.weight(isMarked ? .semibold : .regular))
        .foregroundStyle(LearnColor.textPrimary)
    }

    // MARK: A line chart as text

    private var valueList: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            ForEach(chart.labels.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(verbatim: [chart.xLabel, chart.labels[index]].compactMap(\.self).joined(separator: ": "))
                        .foregroundStyle(LearnColor.textSecondary)
                    ForEach(chart.series.indices, id: \.self) { series in
                        let value = chart.text(for: chart.series[series].values[index])
                        Text(verbatim: [chart.series[series].name, value].compactMap(\.self).joined(separator: ": "))
                            .foregroundStyle(LearnColor.textPrimary)
                            .fontWeight(highlighted.contains(series) ? .semibold : nil)
                    }
                }
                .font(LearnFont.callout)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: Where the numbers come from

    @ViewBuilder private var basis: some View {
        switch chart.basis {
        case .source:
            if let source = chart.source {
                Link(destination: source.url) {
                    Text("Source: \(source.label)", comment: "Link under a chart to where its numbers were published.")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.accent)
                        .multilineTextAlignment(.leading)
                        .frame(minWidth: Size.minTouchTarget, minHeight: Size.minTouchTarget, alignment: .leading)
                        .contentShape(Rectangle())
                }
            }
        case .calculated:
            caption(Text("Calculated: \(chart.note ?? "")", comment: "Under a chart whose numbers follow from a rule. The value is the rule."))
        case .example:
            caption(Text("Example numbers, to show the idea", comment: "Under a chart whose numbers are made up."))
        }
    }

    private func caption(_ text: Text) -> some View {
        text
            .font(LearnFont.footnote)
            .foregroundStyle(LearnColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// One row of a bar or parts chart. Positions are fractions of the full width.
nonisolated struct TeachBar: Hashable {
    let label: String
    let text: String
    let start: Double
    let length: Double

    /// Bars all start at zero and the longest fills the width. Parts start where the one before
    /// ended, and together they fill it.
    static func bars(for chart: TeachChart) -> [TeachBar] {
        let values = chart.series.first?.values ?? []
        let full = chart.kind == .parts ? values.reduce(0, +) : values.max() ?? 0
        guard full > 0 else { return [] }
        var start = 0.0
        return zip(chart.labels, values).map { label, value in
            defer { if chart.kind == .parts { start += value / full } }
            return TeachBar(label: label, text: chart.text(for: value), start: start, length: value / full)
        }
    }
}

/// A bar with a square start and a rounded end. A value above zero is always at least a sliver.
private nonisolated struct TeachBarShape: Shape {
    let start: Double
    let length: Double

    func path(in rect: CGRect) -> Path {
        guard length > 0 else { return Path() }
        let width = max(rect.width * length, Spacing.xxs / 2)
        let x = min(rect.width * start, rect.width - width)
        let radius = min(Spacing.xxs, width / 2)
        return UnevenRoundedRectangle(bottomTrailingRadius: radius, topTrailingRadius: radius, style: .continuous)
            .path(in: CGRect(x: rect.minX + x, y: rect.minY, width: width, height: rect.height))
    }
}

/// Reads a row as one element, and says when it is the highlighted one.
private struct SpokenRow: ViewModifier {
    let text: String
    let isMarked: Bool

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(isMarked ? Text("Highlighted: \(text)") : Text(verbatim: text))
    }
}

#Preview("Bars") {
    TeachChartView(chart: TeachPicturePreviewData.bars, highlighted: [1])
        .padding()
}

#Preview("Parts, dark") {
    TeachChartView(chart: TeachPicturePreviewData.parts, highlighted: [2])
        .padding()
        .preferredColorScheme(.dark)
}

#Preview("Line") {
    TeachChartView(chart: TeachPicturePreviewData.lines, highlighted: [1])
        .padding()
}

#Preview("Line, largest type") {
    ScrollView {
        TeachChartView(chart: TeachPicturePreviewData.lines, highlighted: [1])
            .padding()
    }
    .dynamicTypeSize(.accessibility5)
}
