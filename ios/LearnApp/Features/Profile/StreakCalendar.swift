import DesignSystem
import Models
import SwiftUI

/// The streak calendar on Profile (docs/19-screens.md, S38 item 2): practice days filled, frozen
/// days with a snowflake, today outlined. Arrows go back up to 6 months.
struct StreakCalendar: View {
    let today: LocalDay
    let practiceDays: Set<LocalDay>
    let frozenDays: Set<LocalDay>

    private static let monthsBack = 6

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// 0 is this month, -1 the month before.
    @State private var offset = 0
    /// The narrowest a week can be: seven day circles with a gap.
    @ScaledMetric(relativeTo: .footnote) private var weekWidth = (Spacing.lg + Spacing.xxs) * 7

    private var month: CalendarMonth { CalendarMonth(containing: today).adding(months: offset) }

    var body: some View {
        VStack(spacing: Spacing.xs) {
            header
            // Seven columns of the largest text are wider than the screen, so the weeks scroll sideways.
            ScrollView(.horizontal) {
                grid.containerRelativeFrame(.horizontal) { width, _ in max(width, weekWidth) }
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .defaultScrollAnchor(UnitPoint(x: Double(todayColumn) / 6, y: 0.5))
        }
        .padding(.vertical, Spacing.xs)
    }

    /// Today's column (0 to 6), so today is on screen when the weeks scroll.
    private var todayColumn: Int {
        let blanks = CalendarMonth(containing: today).leadingBlanks(firstWeekday: calendar.firstWeekday)
        return (blanks + today.day - 1) % 7
    }

    private var header: some View {
        // The month needs the full width at the largest sizes.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout())
        return layout {
            Text(date(month.firstDay), format: style.month(.wide).year())
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: Spacing.xs) {
                arrow("chevron.left", label: Text("Previous month"), by: -1)
                    .disabled(offset <= -Self.monthsBack)
                arrow("chevron.right", label: Text("Next month"), by: 1)
                    .disabled(offset >= 0)
            }
        }
    }

    private func arrow(_ systemImage: String, label: Text, by step: Int) -> some View {
        Button { offset += step } label: {
            Image(systemName: systemImage)
                .font(LearnFont.headline)
                .frame(minWidth: Size.minTouchTarget, minHeight: Size.minTouchTarget)
                .contentShape(Rectangle())
        }
        // Several buttons share this list row, so each needs its own tap area.
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
    }

    // Not a `LazyVGrid`: inside a List it makes the accessibility audit run out of time.
    private var grid: some View {
        let blanks = month.leadingBlanks(firstWeekday: calendar.firstWeekday)
        let cells: [LocalDay?] = Array(repeating: nil, count: blanks) + month.days
        return Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(verbatim: symbol)
                        .font(LearnFont.caption)
                        .foregroundStyle(LearnColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }
            }
            ForEach(Array(stride(from: 0, to: cells.count, by: 7)), id: \.self) { start in
                GridRow {
                    ForEach(start..<min(start + 7, cells.count), id: \.self) { index in
                        if let day = cells[index] {
                            DayCell(day: day, state: state(of: day), isToday: day == today, label: label(for: day))
                        } else {
                            Color.clear
                                .gridCellUnsizedAxes([.horizontal, .vertical])
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
        }
    }

    /// Weekday initials, starting on the learner's first day of the week.
    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return Array(symbols[start...] + symbols[..<start])
    }

    private func state(of day: LocalDay) -> DayCell.DayState {
        if practiceDays.contains(day) { return .done }
        if frozenDays.contains(day) { return .frozen }
        return day > today ? .upcoming : .missed
    }

    private func label(for day: LocalDay) -> Text {
        let name = date(day).formatted(style.month(.wide).day())
        return switch state(of: day) {
        case .done: Text("\(name), done")
        case .frozen: Text("\(name), saved by a streak freeze")
        case .missed, .upcoming: Text(verbatim: name)
        }
    }

    // `LocalDay` has no time zone, so its name is formatted in the zone it is built in.
    private var style: Date.FormatStyle { Date.FormatStyle(locale: locale, timeZone: .gmt) }

    private func date(_ day: LocalDay) -> Date {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = .gmt
        return gregorian.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 12)) ?? .now
    }
}

/// One day. The shape and glyph carry the state, never the color alone.
private struct DayCell: View {
    enum DayState { case done, frozen, missed, upcoming }

    let day: LocalDay
    let state: DayState
    let isToday: Bool
    let label: Text

    @ScaledMetric(relativeTo: .footnote) private var size = Spacing.lg

    var body: some View {
        content
            .font(LearnFont.footnote)
            .frame(maxWidth: size, minHeight: size, maxHeight: size)
            .background { if state == .done { Circle().fill(LearnColor.accent) } }
            .overlay { if isToday { Circle().strokeBorder(LearnColor.textPrimary, lineWidth: Size.borderWidth) } }
            // Never shorter than the circle, or rows overlap at large text sizes.
            .frame(maxWidth: .infinity, minHeight: max(Size.minTouchTarget, size))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityValue(isToday ? Text("Today") : Text(verbatim: ""))
            // VoiceOver gets the whole grid cell, not just the number.
            .contentShape(.accessibility, Rectangle())
    }

    @ViewBuilder
    private var content: some View {
        if state == .frozen {
            Image(systemName: "snowflake").foregroundStyle(LearnColor.accent)
        } else {
            Text(day.day, format: .number)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(state == .done ? LearnColor.textOnAccent : LearnColor.textSecondary)
        }
    }
}

private struct CalendarPreview: View {
    private func day(_ number: Int) -> LocalDay { LocalDay(year: 2026, month: 12, day: number) }

    var body: some View {
        List {
            StreakCalendar(
                today: day(22),
                practiceDays: Set((12...16).map(day) + (18...21).map(day)),
                frozenDays: [day(17)]
            )
        }
    }
}

#Preview("Light") { CalendarPreview() }

#Preview("Dark") { CalendarPreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { CalendarPreview().dynamicTypeSize(.accessibility5) }
