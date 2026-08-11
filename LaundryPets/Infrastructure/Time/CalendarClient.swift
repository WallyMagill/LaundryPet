import Foundation

nonisolated struct CalendarClient: Sendable {
    var addingDays: @Sendable (_ days: Int, _ date: Date) -> Date?
    var nextWeekday: @Sendable (
        _ weekday: LaundryDomain.Weekday,
        _ interval: Int,
        _ date: Date
    ) -> Date?

    init(
        addingDays: @escaping @Sendable (_ days: Int, _ date: Date) -> Date?,
        nextWeekday: @escaping @Sendable (
            _ weekday: LaundryDomain.Weekday,
            _ interval: Int,
            _ date: Date
        ) -> Date?
    ) {
        self.addingDays = addingDays
        self.nextWeekday = nextWeekday
    }

    static let live = CalendarClient(calendar: .autoupdatingCurrent)

    static let gregorianUTC: CalendarClient = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return CalendarClient(calendar: calendar)
    }()

    private init(calendar: Calendar) {
        addingDays = { days, date in
            calendar.date(byAdding: .day, value: days, to: date)
        }
        nextWeekday = { weekday, interval, date in
            guard let first = calendar.nextDate(
                after: date,
                matching: DateComponents(weekday: weekday.rawValue),
                matchingPolicy: .nextTime,
                repeatedTimePolicy: .first,
                direction: .forward
            ) else {
                return nil
            }

            guard interval > 1 else { return first }
            return calendar.date(byAdding: .weekOfYear, value: interval - 1, to: first)
        }
    }
}
