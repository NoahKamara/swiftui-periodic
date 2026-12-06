//
//  CalendarMonth.swift
//
//  Copyright © 2024 Noah Kamara.
//

import Foundation

/// A month on the calendar, independent of time and time zone.
public struct CalendarMonth: Hashable, Comparable, Sendable, Identifiable {
    public var year: Int
    public var month: Int

    public var id: Self {
        self
    }

    public init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    public init(containing date: CalendarDate) {
        self.init(year: date.year, month: date.month)
    }

    public init(containing date: Date, in calendar: Calendar = .current) {
        self.init(containing: CalendarDate(date, in: calendar))
    }

    public static func current(in calendar: Calendar = .current) -> CalendarMonth {
        CalendarMonth(containing: .today(in: calendar))
    }

    public var firstDay: CalendarDate {
        CalendarDate(year: self.year, month: self.month, day: 1)
    }

    public func contains(_ date: CalendarDate) -> Bool {
        date.year == self.year && date.month == self.month
    }

    public func adding(months: Int, in calendar: Calendar = .current) -> CalendarMonth {
        let date = calendar.date(byAdding: .month, value: months, to: self.firstDay.startDate(in: calendar))!
        return CalendarMonth(containing: date, in: calendar)
    }

    /// The number of months from `other` to this month; negative if this month is earlier.
    public func months(from other: CalendarMonth, in calendar: Calendar = .current) -> Int {
        calendar.dateComponents(
            [.month],
            from: other.firstDay.startDate(in: calendar),
            to: self.firstDay.startDate(in: calendar)
        ).month!
    }

    /// The days shown in a month grid: always 6 full weeks, starting on
    /// `calendar.firstWeekday`, so every month has the same height.
    public func gridDays(in calendar: Calendar = .current) -> [CalendarDate] {
        let start = self.gridStart(in: calendar)
        return (0..<Self.gridDayCount).map { start.adding(days: $0, in: calendar) }
    }

    /// The span of time covered by ``gridDays(in:)``, including leading and
    /// trailing days from neighboring months. Use it to query a data store.
    public func gridInterval(in calendar: Calendar = .current) -> DateInterval {
        let start = self.gridStart(in: calendar)
        let end = start.adding(days: Self.gridDayCount, in: calendar)
        return DateInterval(start: start.startDate(in: calendar), end: end.startDate(in: calendar))
    }

    static let gridDayCount = 42

    private func gridStart(in calendar: Calendar) -> CalendarDate {
        let first = self.firstDay
        let weekday = calendar.component(.weekday, from: first.startDate(in: calendar))
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        return first.adding(days: -leading, in: calendar)
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.year, lhs.month) < (rhs.year, rhs.month)
    }
}
