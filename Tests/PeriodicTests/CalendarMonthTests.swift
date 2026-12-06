//
//  CalendarMonthTests.swift
//
//  Copyright © 2024 Noah Kamara.
//

import Foundation
@testable import Periodic
import Testing

private func gregorian(firstWeekday: Int, timeZone: String = "Europe/Berlin") -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.firstWeekday = firstWeekday
    calendar.timeZone = TimeZone(identifier: timeZone)!
    return calendar
}

struct CalendarMonthTests {
    @Test func gridStartsOnSundayWhenFirstWeekdayIsSunday() {
        // December 1, 2026 is a Tuesday.
        let days = CalendarMonth(year: 2026, month: 12).gridDays(in: gregorian(firstWeekday: 1))
        #expect(days.count == 42)
        #expect(days.first == CalendarDate(year: 2026, month: 11, day: 29))
        #expect(days.last == CalendarDate(year: 2027, month: 1, day: 9))
    }

    @Test func gridStartsOnMondayWhenFirstWeekdayIsMonday() {
        let days = CalendarMonth(year: 2026, month: 12).gridDays(in: gregorian(firstWeekday: 2))
        #expect(days.first == CalendarDate(year: 2026, month: 11, day: 30))
    }

    @Test func monthStartingOnFirstWeekdayHasNoLeadingDays() {
        // February 1, 2027 is a Monday.
        let days = CalendarMonth(year: 2027, month: 2).gridDays(in: gregorian(firstWeekday: 2))
        #expect(days.first == CalendarDate(year: 2027, month: 2, day: 1))
    }

    @Test func leapFebruary() {
        let days = CalendarMonth(year: 2028, month: 2).gridDays(in: gregorian(firstWeekday: 2))
        #expect(days.contains(CalendarDate(year: 2028, month: 2, day: 29)))
        #expect(Set(days).count == 42)
    }

    @Test func gridIsContiguousAcrossDaylightSavingChange() {
        // Berlin switches to summer time on March 28, 2027.
        let calendar = gregorian(firstWeekday: 2)
        let days = CalendarMonth(year: 2027, month: 3).gridDays(in: calendar)
        for (previous, next) in zip(days, days.dropFirst()) {
            #expect(previous.adding(days: 1, in: calendar) == next)
        }
    }

    @Test func gridIntervalCoversWholeGrid() {
        let calendar = gregorian(firstWeekday: 2)
        let month = CalendarMonth(year: 2026, month: 12)
        let interval = month.gridInterval(in: calendar)
        let days = month.gridDays(in: calendar)
        #expect(interval.start == days.first!.startDate(in: calendar))
        #expect(interval.end == days.last!.adding(days: 1, in: calendar).startDate(in: calendar))
    }

    @Test func addingMonthsWrapsYears() {
        let calendar = gregorian(firstWeekday: 2)
        #expect(CalendarMonth(year: 2026, month: 12).adding(months: 1, in: calendar) == CalendarMonth(
            year: 2027,
            month: 1
        ))
        #expect(CalendarMonth(year: 2026, month: 1).adding(months: -1, in: calendar) == CalendarMonth(
            year: 2025,
            month: 12
        ))
    }

    @Test func calendarDateFollowsCalendarTimeZone() throws {
        // 23:30 UTC on Dec 3 is already Dec 4 in Berlin.
        let instant = try #require(ISO8601DateFormatter().date(from: "2026-12-03T23:30:00Z"))
        #expect(CalendarDate(instant, in: gregorian(firstWeekday: 2)) == CalendarDate(year: 2026, month: 12, day: 4))
        #expect(CalendarDate(instant, in: gregorian(firstWeekday: 2, timeZone: "UTC")) == CalendarDate(
            year: 2026,
            month: 12,
            day: 3
        ))
    }
}
