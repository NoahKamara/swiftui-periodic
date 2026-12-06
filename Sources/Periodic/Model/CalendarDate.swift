//
//  CalendarDate.swift
//
//  Copyright © 2024 Noah Kamara.
//

import Foundation

/// A day on the calendar, independent of time and time zone.
///
/// "December 3" is a civil date, not an instant. Storing it as a `Date` lets it
/// drift across midnight when the time zone changes. `CalendarDate` stores only
/// the year, month, and day, so it's safe to use as a dictionary key or a
/// selection value:
///
/// ```swift
/// let events: [CalendarDate: [Event]] = ...
/// events[day]
/// ```
///
/// The fields are interpreted in whichever `Calendar` you pass to the conversion
/// methods, usually the one from the SwiftUI environment.
public struct CalendarDate: Hashable, Comparable, Sendable, Identifiable {
    public var year: Int
    public var month: Int
    public var day: Int

    public var id: Self {
        self
    }

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// The calendar day containing `date` in `calendar` (including its time zone).
    public init(_ date: Date, in calendar: Calendar = .current) {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: components.year!, month: components.month!, day: components.day!)
    }

    /// Fails if `components` is missing a year, month, or day.
    public init?(_ components: DateComponents) {
        guard let year = components.year, let month = components.month, let day = components.day else {
            return nil
        }
        self.init(year: year, month: month, day: day)
    }

    public static func today(in calendar: Calendar = .current) -> CalendarDate {
        CalendarDate(Date(), in: calendar)
    }

    public var dateComponents: DateComponents {
        DateComponents(year: self.year, month: self.month, day: self.day)
    }

    /// The first instant of this day in `calendar`'s time zone.
    public func startDate(in calendar: Calendar = .current) -> Date {
        calendar.date(from: self.dateComponents)!
    }

    /// The interval from the start of this day to the start of the next.
    public func interval(in calendar: Calendar = .current) -> DateInterval {
        calendar.dateInterval(of: .day, for: self.startDate(in: calendar))!
    }

    public func adding(days: Int, in calendar: Calendar = .current) -> CalendarDate {
        let date = calendar.date(byAdding: .day, value: days, to: self.startDate(in: calendar))!
        return CalendarDate(date, in: calendar)
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}
