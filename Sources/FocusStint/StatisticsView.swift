import FocusStintCore
import SwiftUI

/// Totals and a heatmap of the focus time of the last year.
struct StatisticsView: View {
    let history: FocusHistory
    private let calendar = Calendar.focusDays

    var body: some View {
        // Refreshed every minute, so the window moves on to the next day by itself.
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let today = context.date
            let weeks = HeatmapWeek.weeks(53, endingOn: today)
            VStack(alignment: .leading, spacing: 28) {
                HStack(alignment: .top, spacing: 48) {
                    Total(title: "Today", value: focusText(seconds: history.seconds(on: today)))
                    Total(title: "This week", value: focusText(
                        seconds: history.seconds(from: weeks.last!.id, through: today)))
                    Total(title: "Last 12 months", value: focusText(
                        seconds: history.seconds(from: weeks.first!.id, through: today)))
                    Total(title: "Current streak", value: streakText(history.streak(endingOn: today)))
                }
                Heatmap(history: history, weeks: weeks, calendar: calendar)
                if history.isInCloud == false {
                    Label(
                        "iCloud Drive can't be reached. Your statistics are saved on this Mac.",
                        systemImage: "exclamationmark.icloud")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(28)
        .fixedSize()
    }

    private func streakText(_ days: Int) -> String {
        days == 1 ? "1 day" : "\(days) days"
    }
}

private struct Total: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 24, weight: .medium, design: .rounded))
                .monospacedDigit()
            Text(title).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct Heatmap: View {
    let history: FocusHistory
    let weeks: [HeatmapWeek]
    let calendar: Calendar

    @State private var hoveredDay: Date?
    private let cell: CGFloat = 12
    private let gap: CGFloat = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom, spacing: 8) {
                weekdayNames
                HStack(alignment: .bottom, spacing: gap) {
                    ForEach(weeks) { week in
                        VStack(spacing: gap) {
                            monthName(of: week)
                            ForEach(0..<7, id: \.self) { row in
                                square(for: week.days[row])
                            }
                        }
                    }
                }
            }
            HStack {
                Text(hoveredDay.map(description) ?? "Point at a day to see its focus time.")
                    .foregroundStyle(hoveredDay == nil ? .secondary : .primary)
                Spacer()
                legend
            }
            .font(.callout)
        }
    }

    /// Every other weekday, as there is no room for all of them.
    private var weekdayNames: some View {
        VStack(alignment: .trailing, spacing: gap) {
            ForEach(0..<7, id: \.self) { row in
                let weekday = (calendar.firstWeekday - 1 + row) % 7
                Text([1, 3, 5].contains(weekday) ? calendar.shortWeekdaySymbols[weekday] : "")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize()
                    .frame(height: cell)
            }
        }
        .accessibilityHidden(true)
    }

    private func monthName(of week: HeatmapWeek) -> some View {
        Text(week.showsMonth ? week.id.formatted(.dateTime.month(.abbreviated)) : "")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .fixedSize()
            .frame(width: cell, height: 14, alignment: .leading)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func square(for day: Date?) -> some View {
        if let day {
            Square(level: HeatmapWeek.level(forSeconds: history.seconds(on: day)), size: cell)
                .overlay {
                    if hoveredDay == day {
                        RoundedRectangle(cornerRadius: 3).strokeBorder(.primary, lineWidth: 1.5)
                    }
                }
                // Includes the gaps, so the text doesn't flicker between days.
                .padding(gap / 2)
                .contentShape(Rectangle())
                .onHover { inside in
                    if inside {
                        hoveredDay = day
                    } else if hoveredDay == day {
                        hoveredDay = nil
                    }
                }
                .padding(-gap / 2)
                .accessibilityElement()
                .accessibilityLabel(description(of: day))
        } else {
            Color.clear.frame(width: cell, height: cell)
        }
    }

    private func description(of day: Date) -> String {
        let seconds = history.seconds(on: day)
        let focus = seconds < 60 ? "No focus time" : focusText(seconds: seconds)
        return "\(focus) on \(day.formatted(.dateTime.weekday(.wide).day().month(.wide).year()))"
    }

    private var legend: some View {
        HStack(spacing: gap) {
            Text("Less").padding(.trailing, 3)
            ForEach(Array(["None", "Under 1 h", "1 to 2 h", "2 to 4 h", "4 h or more"].enumerated()), id: \.offset) {
                Square(level: $0.offset, size: cell).help($0.element)
            }
            Text("More").padding(.leading, 3)
        }
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }
}

private struct Square: View {
    let level: Int
    let size: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(level == 0 ? Color.primary.opacity(0.08) : .tomato.opacity([0.3, 0.52, 0.76, 1][level - 1]))
            .frame(width: size, height: size)
    }
}
