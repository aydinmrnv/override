import Charts
import DesignSystem
import Models
import SwiftUI

/// The plot of a line chart, with one or two lines. Two lines differ in color and dash, and a
/// legend names them.
struct TeachLineChart: View {
    let chart: TeachChart
    let highlighted: Set<Int>

    @ScaledMetric(relativeTo: .footnote) private var plotHeight: CGFloat = 180

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            if chart.series.count > 1 { legend }
            Chart {
                ForEach(chart.series.indices, id: \.self) { series in
                    ForEach(chart.labels.indices, id: \.self) { index in
                        LineMark(
                            x: .value(chart.xLabel ?? "", chart.labels[index]),
                            y: .value(chart.title, chart.series[series].values[index]),
                            series: .value("", series)
                        )
                        .foregroundStyle(color(series))
                        .lineStyle(stroke(series))
                        .accessibilityLabel(Text(verbatim: [chart.series[series].name, chart.labels[index]].compactMap(\.self).joined(separator: ", ")))
                        .accessibilityValue(Text(verbatim: chart.text(for: chart.series[series].values[index])))
                    }
                }
            }
            .chartXScale(domain: chart.labels)
            .chartXAxis {
                AxisMarks(values: chart.labels) { _ in
                    AxisValueLabel()
                        .font(LearnFont.caption)
                        .foregroundStyle(LearnColor.textSecondary)
                }
            }
            .chartYAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine().foregroundStyle(LearnColor.border)
                    AxisValueLabel {
                        if let number = value.as(Double.self) {
                            Text(verbatim: chart.text(for: number))
                                .font(LearnFont.caption)
                                .foregroundStyle(LearnColor.textSecondary)
                        }
                    }
                }
            }
            .chartLegend(.hidden)
            .frame(height: plotHeight)
            if let xLabel = chart.xLabel {
                Text(verbatim: xLabel)
                    .font(LearnFont.caption)
                    .foregroundStyle(LearnColor.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            ForEach(chart.series.indices, id: \.self) { series in
                HStack(spacing: Spacing.xs) {
                    LegendLine()
                        .stroke(color(series), style: stroke(series))
                        .frame(width: Spacing.md, height: Spacing.xs)
                        .accessibilityHidden(true)
                    Text(verbatim: chart.series[series].name ?? "")
                        .font(LearnFont.footnote.weight(highlighted.contains(series) ? .semibold : .regular))
                        .foregroundStyle(LearnColor.textPrimary)
                }
            }
        }
    }

    /// The accent goes to the highlighted line, or to the first one when none is.
    private func color(_ series: Int) -> Color {
        let isMarked = highlighted.isEmpty ? series == 0 : highlighted.contains(series)
        return isMarked ? LearnColor.accent : LearnColor.textTertiary
    }

    private func stroke(_ series: Int) -> StrokeStyle {
        StrokeStyle(
            lineWidth: OptionCardMetrics.emphasisBorderWidth, lineCap: .round, lineJoin: .round,
            dash: series == 0 ? [] : [Spacing.xxs, Spacing.xs]
        )
    }
}

private nonisolated struct LegendLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}
