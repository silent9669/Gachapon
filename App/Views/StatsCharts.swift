// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import SwiftUI

/// Hours and minutes that count up from zero when they first appear. Instant when motion is reduced.
struct CountUpDuration: View {
    @Environment(\.motionReduced) private var reduced
    let seconds: TimeInterval
    var units: Set<Duration.UnitsFormatStyle.Unit> = [.hours, .minutes]
    @State private var shown: TimeInterval?

    var body: some View {
        let value = shown ?? (reduced ? seconds : 0)
        Text(Duration.seconds(value).formatted(.units(allowed: units, width: units.count > 1 ? .abbreviated : .narrow)))
            .monospacedDigit()
            .contentTransition(.numericText(value: value))
            .task(id: seconds) { withAnimation(reduced ? nil : .smooth(duration: 0.9)) { shown = seconds } }
    }
}

/// Drives a 0 → 1 reveal once the view appears; charts scale their marks by it. Stays at 1 when reduced.
struct RevealModifier: ViewModifier {
    @Environment(\.motionReduced) private var reduced
    @Binding var progress: Double
    let delay: Double

    func body(content: Content) -> some View {
        content.task {
            guard !reduced else { progress = 1; return }
            withAnimation(.smooth(duration: 0.8).delay(delay)) { progress = 1 }
        }
    }
}

/// Play time per day, drawn in from the baseline; today stands out.
struct DailyBars: View {
    let stats: PlayStats
    let days: Int
    @State private var reveal = 0.0

    var body: some View {
        let totals = stats.dailyTotals(days: days)
        // An hour fills the chart at least, so a few minutes don't look like a long day.
        let top = max(3600, totals.map(\.seconds).max() ?? 0)
        HStack(spacing: 8) {
            ForEach(totals, id: \.day) { total in
                let isToday = total.day == totals.last?.day
                VStack(spacing: 6) {
                    GeometryReader { proxy in
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color(nsColor: .textColor).opacity(isToday ? 1 : 0.35))
                            .frame(height: total.seconds > 0 ? max(4, proxy.size.height * total.seconds / top * reveal) : 2)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                    }
                    Text(total.day, format: .dateTime.weekday(.narrow))
                        .font(.caption2.weight(isToday ? .bold : .regular))
                        .foregroundStyle(isToday ? .primary : .secondary)
                }
                .help(Duration.seconds(total.seconds).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)))
            }
        }
        .modifier(RevealModifier(progress: $reveal, delay: 0.1))
    }
}

/// One thin capacity-style bar split into per-game segments, each drawn to its share
/// of the total from the leading edge. A quiet track fills whatever the segments don't.
struct ShareBar: View {
    struct Segment: Identifiable {
        let id: String
        let tint: Color
        let value: Double
    }

    let segments: [Segment]
    @State private var reveal = 0.0

    var body: some View {
        let total = max(segments.reduce(0) { $0 + $1.value }, .ulpOfOne)
        let gaps = CGFloat(max(0, segments.count - 1)) * 2
        GeometryReader { proxy in
            HStack(spacing: 2) {
                ForEach(segments) { segment in
                    Capsule()
                        .fill(segment.tint)
                        .frame(width: max(0, (proxy.size.width - gaps) * segment.value / total * reveal))
                }
            }
        }
        .frame(height: 8)
        .background(.primary.opacity(0.08), in: .capsule)
        .modifier(RevealModifier(progress: $reveal, delay: 0.1))
        .accessibilityHidden(true)
    }
}

/// A calendar heatmap: one column per week and one row per weekday, as many weeks as fit, the
/// busiest days strongest.
struct ActivityHeatmap: View {
    let stats: PlayStats
    @State private var revealed = false
    @Environment(\.calendar) private var calendar
    @Environment(\.motionReduced) private var reduced
    private static let gap: CGFloat = 3

    var body: some View {
        // The cells grow with the card, within reason.
        GeometryReader { proxy in
            let step = (proxy.size.height + Self.gap) / 7
            grid(step: step, weeks: max(1, Int((proxy.size.width + Self.gap) / step)))
        }
        .frame(minHeight: 88, maxHeight: 130)
        .opacity(revealed || reduced ? 1 : 0)
        .motionAnimation(.smooth(duration: 0.35), value: revealed)
        .task { revealed = true }
        .accessibilityHidden(true)
    }

    private func grid(step: CGFloat, weeks: Int) -> some View {
        // Whole weeks, so the grid's first column starts on the calendar's first weekday.
        let today = calendar.startOfDay(for: .now)
        let weekday = (calendar.component(.weekday, from: today) - calendar.firstWeekday + 7) % 7
        let totals = stats.dailyTotals(days: weeks * 7 - (6 - weekday))
        let peak = max(totals.map(\.seconds).max() ?? 0, 1), side = step - Self.gap
        return Canvas { context, _ in
            for (index, total) in totals.enumerated() {
                let rect = CGRect(x: CGFloat(index / 7) * step, y: CGFloat(index % 7) * step, width: side, height: side)
                context.fill(Path(roundedRect: rect, cornerRadius: side / 4, style: .continuous),
                    with: .style(.primary.opacity(total.seconds > 0 ? 0.3 + 0.6 * total.seconds / peak : 0.07)))
            }
        }
    }
}

/// One calendar month of play: weekday headers in `firstWeekday` order, blank cells outside
/// the month, accent-intensity fills like the heatmap and a ring on today. The chevrons page
/// back at most 24 months and never before the first recorded session.
struct MonthCalendar: View {
    let stats: PlayStats
    var game: String?
    /// Tight strips shrink the day cells; Home keeps the default 24 pt.
    var cellHeight: CGFloat = 24
    @Environment(\.calendar) private var calendar
    @Environment(\.motionReduced) private var reduced
    @State private var offset = 0
    @State private var revealed = false

    private var shownMonth: Date {
        let today = calendar.startOfDay(for: .now)
        return calendar.date(byAdding: .month, value: offset, to: today) ?? today
    }

    private var monthStart: Date {
        calendar.dateInterval(of: .month, for: shownMonth)?.start ?? shownMonth
    }

    private var currentMonth: Date {
        calendar.dateInterval(of: .month, for: .now)?.start ?? .now
    }

    private var earliestMonth: Date {
        guard let first = stats.earliestSession,
            let month = calendar.dateInterval(of: .month, for: first)?.start else { return currentMonth }
        let floor = calendar.date(byAdding: .month, value: -23, to: currentMonth) ?? month
        return max(month, floor)
    }

    var body: some View {
        let cells = stats.monthTotals(month: shownMonth, game: game)
        let peak = max(cells.compactMap { $0?.seconds }.max() ?? 0, 1)
        VStack(spacing: 4) {
            HStack {
                chevron("chevron.left") { offset -= 1 }
                    .disabled(monthStart <= earliestMonth)
                Text(monthStart, format: .dateTime.month(.wide).year())
                    .font(compact ? .caption.weight(.medium) : .callout.weight(.medium))
                    .frame(maxWidth: .infinity)
                chevron("chevron.right") { offset += 1 }
                    .disabled(offset >= 0)
            }
            // A fixed Grid with fixed-height cells: inside a fixedSize Form, deriving a
            // cell's height from the proposed width feeds back into layout forever.
            Grid(horizontalSpacing: 3, verticalSpacing: 3) {
                GridRow {
                    ForEach(0..<7, id: \.self) { column in
                        Text(verbatim: Self.weekdayName(column, calendar: calendar))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                ForEach(Array(Self.weeks(cells).enumerated()), id: \.offset) { _, week in
                    GridRow {
                        ForEach(Array(week.enumerated()), id: \.offset) { _, cell in
                            CalendarDayCell(day: cell, peak: peak, height: cellHeight,
                                revealed: revealed, reduced: reduced, calendar: calendar)
                        }
                    }
                }
            }
        }
        .task { revealed = true }
    }

    /// Small chevrons under the ~20 pt header a tight strip allows, the icon style elsewhere.
    @ViewBuilder private func chevron(_ systemName: String, action: @escaping () -> Void) -> some View {
        if compact {
            Button(action: action) {
                Image(systemName: systemName)
                    .font(.caption.weight(.semibold))
                    .frame(width: 20, height: 20)
                    .contentShape(.rect)
            }
            .buttonStyle(.mgPlain)
            .foregroundStyle(.secondary)
        } else {
            Button(action: action) { Image(systemName: systemName) }
                .buttonStyle(.mgIcon)
        }
    }

    /// `monthTotals` returns whole weeks, so this splits it into rows of seven for the Grid.
    nonisolated static func weeks(_ cells: [PlayStats.DayTotal?]) -> [[PlayStats.DayTotal?]] {
        stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<min($0 + 7, cells.count)]) }
    }

    /// `veryShortWeekdaySymbols` is already ordered Sunday-first; rotate it to firstWeekday.
    nonisolated static func weekdayName(_ column: Int, calendar: Calendar) -> String {
        let symbols = calendar.veryShortWeekdaySymbols
        return symbols[(calendar.firstWeekday - 1 + column) % 7]
    }

    private var compact: Bool { cellHeight <= 20 }
}

/// One day cell shared by the month grid and the week row: accent-intensity fill like the
/// heatmap, a ring on today, the same reveal and the same tooltip.
private struct CalendarDayCell: View {
    let day: PlayStats.DayTotal?
    let peak: TimeInterval
    let height: CGFloat
    let revealed: Bool
    let reduced: Bool
    let calendar: Calendar

    var body: some View {
        if let day {
            let isToday = calendar.isDateInToday(day.day)
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(day.seconds > 0
                    ? Color.accentColor.opacity(0.28 + 0.72 * min(1, day.seconds / peak))
                    : Color.primary.opacity(0.06))
                .overlay {
                    Text(day.day, format: .dateTime.day())
                        .font(.caption2)
                        .foregroundStyle(isToday || day.seconds / peak > 0.6 ? .white : .primary)
                }
                .overlay {
                    if isToday {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(Color.accentColor, lineWidth: 1.5)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .help(day.seconds > 0
                    ? Text("\(day.day.formatted(date: .abbreviated, time: .omitted)) · \(Duration.seconds(day.seconds).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)))")
                    : Text(day.day, format: .dateTime.day().month().year()))
                .opacity(revealed || reduced ? 1 : 0)
                .motionAnimation(.smooth(duration: 0.35), value: revealed)
        } else {
            Color.clear.frame(maxWidth: .infinity).frame(height: height)
        }
    }
}
