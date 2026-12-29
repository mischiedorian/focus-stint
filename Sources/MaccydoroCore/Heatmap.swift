import Foundation

/// The days of the heatmap: one column per week, one row per weekday.
public struct HeatmapWeek: Identifiable, Equatable, Sendable {
    /// The first day of the week.
    public let id: Date
    /// Seven days in the user's weekday order. Days in the future are nil.
    public let days: [Date?]
    /// Whether the name of the month belongs above this week.
    public let showsMonth: Bool

    public static func weeks(
        _ count: Int, endingOn today: Date, calendar: Calendar = .focusDays
    ) -> [HeatmapWeek] {
        let today = calendar.startOfDay(for: today)
        let sinceWeekStart = (calendar.component(.weekday, from: today) - calendar.firstWeekday + 7) % 7
        let lastStart = calendar.day(-sinceWeekStart, from: today)
        let starts = (0..<count).map { calendar.day(($0 - count + 1) * 7, from: lastStart) }
        let months = starts.map { calendar.component(.month, from: $0) }

        return starts.enumerated().map { index, start in
            let days = (0..<7).map { calendar.day($0, from: start) }
            // The first month only gets its name when there is room before the next one.
            let showsMonth = index == 0
                ? months.prefix(3).allSatisfy { $0 == months[0] }
                : months[index] != months[index - 1]
            return HeatmapWeek(id: start, days: days.map { $0 <= today ? $0 : nil }, showsMonth: showsMonth)
        }
    }

    /// The strength of a day's color: 0 for none, then under 1, 2 and 4 hours, and more.
    public static func level(forSeconds seconds: Int) -> Int {
        switch seconds {
        case ..<60: 0
        case ..<3600: 1
        case ..<7200: 2
        case ..<14400: 3
        default: 4
        }
    }
}

/// Focus time in hours and minutes, such as "1 h 40 min".
public func focusText(seconds: Int) -> String {
    let (hours, minutes) = (seconds / 3600, seconds % 3600 / 60)
    if hours == 0 { return "\(minutes) min" }
    return minutes == 0 ? "\(hours) h" : "\(hours) h \(minutes) min"
}

extension Calendar {
    /// Days as stored in the history, with the first weekday and time zone of the user.
    public static var focusDays: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .current
        calendar.timeZone = .autoupdatingCurrent
        calendar.firstWeekday = Calendar.current.firstWeekday
        return calendar
    }

    /// Such as "2026-12-29", which sorts by date.
    func dayKey(for date: Date) -> String {
        let parts = dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    func day(_ offset: Int, from date: Date) -> Date {
        self.date(byAdding: .day, value: offset, to: date)!
    }
}
