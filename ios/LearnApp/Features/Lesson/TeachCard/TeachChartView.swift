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
                    .accessibilityRepresentation { spokenPoints }
            }
            basis
        }
        .learnCard()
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
                            // The whole: what the parts add up to, or 100%.
                            if chart.kind == .parts || TeachBar.whole(of: chart) != nil {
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

    /// The label and its value side by side, or stacked at accessibility text sizes.
    private func rowText(label: String, value: String, isMarked: Bool) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .lastTextBaseline, spacing: Spacing.sm))
        return layout {
            Text(verbatim: label)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: value)
                .monospacedDigit()
                .layoutPriority(1)
        }
        .fixedSize(horizontal: false, vertical: true)
        .font(LearnFont.callout.weight(isMarked ? .semibold : .regular))
        .foregroundStyle(LearnColor.textPrimary)
    }

    // MARK: A line chart as text

    private var valueList: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            ForEach(chart.labels.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(verbatim: pointText(index))
                        .foregroundStyle(LearnColor.textSecondary)
                    ForEach(chart.series.indices, id: \.self) { series in
                        Text(verbatim: valueText(series, at: index))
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

    /// The plot for VoiceOver: one column per point along the bottom, read with every line's value.
    private var spokenPoints: some View {
        HStack(spacing: 0) {
            ForEach(chart.labels.indices, id: \.self) { index in
                Color.clear
                    .accessibilityElement()
                    .accessibilityLabel(Text(verbatim: ([pointText(index)] + chart.series.indices.map { valueText($0, at: index) }).joined(separator: ", ")))
            }
        }
    }

    private func pointText(_ index: Int) -> String {
        [chart.xLabel, chart.labels[index]].compactMap(\.self).joined(separator: ": ")
    }

    private func valueText(_ series: Int, at index: Int) -> String {
        [chart.series[series].name, chart.text(for: chart.series[series].values[index])].compactMap(\.self).joined(separator: ": ")
    }

    // MARK: Where the numbers come from

    @ViewBuilder private var basis: some View {
        switch chart.basis {
        case .source:
            if let source = chart.source {
                SourceLink(Text("Source: \(source.label)", comment: "Link under a chart to where its numbers were published."), url: source.url)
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

    /// Bars all start at zero. The longest fills the width, except when the values are shares of
    /// a whole: then the whole does, so 45% never looks like all of it. Parts start where the one before
    /// ended, and together they fill it.
    static func bars(for chart: TeachChart) -> [TeachBar] {
        let values = chart.series.first?.values ?? []
        let full = chart.kind == .parts ? values.reduce(0, +) : whole(of: chart) ?? values.max() ?? 0
        guard full > 0 else { return [] }
        var start = 0.0
        return zip(chart.labels, values).map { label, value in
            defer { if chart.kind == .parts { start += value / full } }
            return TeachBar(label: label, text: chart.text(for: value), start: start, length: value / full)
        }
    }

    /// What the bars are a share of: 100 for `%`, 50 for `of 50`. `nil` when they aren't.
    static func whole(of chart: TeachChart) -> Double? {
        guard chart.kind == .bar, let unit = chart.unit else { return nil }
        let whole = unit == "%" ? 100 : unit.hasPrefix("of ") ? Double(unit.dropFirst(3)) : nil
        guard let whole, whole > 0, (chart.series.first?.values.max() ?? 0) <= whole else { return nil }
        return whole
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
