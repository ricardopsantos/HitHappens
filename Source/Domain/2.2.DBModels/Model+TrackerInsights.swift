//
//  Model+TrackerInsights.swift
//  Domain
//

import Foundation
//
import Common

public extension Model {
    /// Answers about a tracker, computed only from the dates of its events
    struct TrackerInsights: Equatable, Sendable {
        /// Days with events needed to say what is usual
        public static let minimumDaysForUsualInterval = 4

        public let lastDate: Date?
        /// Calendar days, not periods of 24 hours: yesterday at 23:00 is 1 day ago
        public let daysSinceLast: Int?
        /// Median of the days between events. The median, because one long pause should not change what is usual
        public let usualIntervalDays: Int?
        public let countThisMonth: Int
        /// Previous month, only until the same moment of the month, so that both periods are comparable
        public let countPreviousMonthSamePeriod: Int

        public init(dates: [Date], now: Date = Date(), calendar: Calendar = .current) {
            let past = dates.filter { $0 <= now }
            let days = Set(past.map { calendar.startOfDay(for: $0) }).sorted()
            func dayCount(_ from: Date, _ to: Date) -> Int {
                calendar.dateComponents([.day], from: from, to: to).day ?? 0
            }

            self.lastDate = past.max()
            self.daysSinceLast = days.last.map { dayCount($0, calendar.startOfDay(for: now)) }

            if days.count >= Self.minimumDaysForUsualInterval {
                let gaps = zip(days, days.dropFirst()).map(dayCount).sorted()
                let middle = gaps.count / 2
                let median = gaps.count.isMultiple(of: 2) ? Double(gaps[middle - 1] + gaps[middle]) / 2 : Double(gaps[middle])
                self.usualIntervalDays = max(1, Int(median.rounded()))
            } else {
                self.usualIntervalDays = nil
            }

            if let month = calendar.dateInterval(of: .month, for: now),
               let previousStart = calendar.date(byAdding: .month, value: -1, to: month.start) {
                let previousEnd = min(month.start, calendar.date(byAdding: .month, value: -1, to: now) ?? month.start)
                self.countThisMonth = past.filter { $0 >= month.start }.count
                self.countPreviousMonthSamePeriod = past.filter { $0 >= previousStart && $0 <= previousEnd && $0 < month.start }.count
            } else {
                self.countThisMonth = 0
                self.countPreviousMonthSamePeriod = 0
            }
        }
    }
}

public extension Model.TrackerInsights {
    /// 25% over the usual, and at least one day more
    var overdueAfterDays: Int? {
        usualIntervalDays.map { max($0 + 1, Int((Double($0) * 1.25).rounded(.up))) }
    }

    var isOverdue: Bool {
        guard let daysSinceLast, let overdueAfterDays else { return false }
        return daysSinceLast >= overdueAfterDays
    }

    /// When to remind the user, at 10:00
    func overdueReminderDate(calendar: Calendar = .current) -> Date? {
        guard let lastDate, let overdueAfterDays,
              let day = calendar.date(byAdding: .day, value: overdueAfterDays, to: calendar.startOfDay(for: lastDate)) else {
            return nil
        }
        return calendar.date(bySettingHour: 10, minute: 0, second: 0, of: day)
    }
}
