import Foundation

nonisolated extension LaundryDomain {
    enum Weekday: Int, CaseIterable, Codable, Sendable {
        case sunday = 1
        case monday
        case tuesday
        case wednesday
        case thursday
        case friday
        case saturday
    }

    enum RecurrenceRule: Codable, Equatable, Hashable, Sendable {
        case everyDays(Int)
        case weekly(weekday: Weekday, interval: Int)
        case asNeeded

        func validate() throws {
            switch self {
            case let .everyDays(days):
                guard (1...365).contains(days) else {
                    throw LaundryDomain.Error.invalidRecurrence
                }
            case let .weekly(_, interval):
                guard (1...52).contains(interval) else {
                    throw LaundryDomain.Error.invalidRecurrence
                }
            case .asNeeded:
                break
            }
        }
    }

    struct RecurrenceCalculator: Sendable {
        let calendar: CalendarClient

        init(calendar: CalendarClient = .live) {
            self.calendar = calendar
        }

        func nextDueDate(after anchor: Date, rule: RecurrenceRule) throws -> Date? {
            try rule.validate()

            let result: Date?
            switch rule {
            case let .everyDays(days):
                result = calendar.addingDays(days, anchor)
            case let .weekly(weekday, interval):
                result = calendar.nextWeekday(weekday, interval, anchor)
            case .asNeeded:
                return nil
            }

            guard let result else {
                throw LaundryDomain.Error.invariantViolation("Unable to calculate the next due date")
            }
            return result
        }
    }
}
