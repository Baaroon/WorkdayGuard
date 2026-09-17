import Foundation

struct DailyTotal: Identifiable, Equatable {
    let date: Date
    let duration: TimeInterval

    var id: Date { date }
}

struct DailyLedger: Codable, Equatable {
    private(set) var totals: [String: TimeInterval] = [:]

    var totalsSnapshot: [String: TimeInterval] {
        totals
    }

    mutating func add(_ interval: DateInterval, calendar: Calendar = .current) {
        guard interval.duration > 0 else { return }

        var cursor = interval.start
        while cursor < interval.end {
            let nextDay = calendar.dateInterval(of: .day, for: cursor)?.end ?? interval.end
            let segmentEnd = min(nextDay, interval.end)
            totals[CalendarDayKey.value(for: cursor, calendar: calendar), default: 0] += segmentEnd.timeIntervalSince(cursor)
            cursor = segmentEnd
        }
    }

    func total(on date: Date, calendar: Calendar = .current) -> TimeInterval {
        totals[CalendarDayKey.value(for: date, calendar: calendar), default: 0]
    }

    func recentDays(
        endingOn date: Date,
        count: Int,
        calendar: Calendar = .current
    ) -> [DailyTotal] {
        let endDate = calendar.startOfDay(for: date)
        return (0..<count).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: endDate) else {
                return nil
            }
            return DailyTotal(date: day, duration: total(on: day, calendar: calendar))
        }
    }

    mutating func merge(maximumTotals incomingTotals: [String: TimeInterval]) {
        for (day, duration) in incomingTotals {
            totals[day] = max(totals[day, default: 0], duration)
        }
    }
}
