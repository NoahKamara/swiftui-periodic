//
//  GridCache.swift
//
//  Copyright © 2024 Noah Kamara.
//

import Foundation

/// Calendar-dependent facts about one cell of a month grid, computed once per
/// month, calendar, and locale.
struct GridDay {
    let date: CalendarDate
    let start: Date
    let label: String
    /// "Tuesday, December 3". Formatting this per render was a measurable share of mount time.
    let accessibilityLabel: String
    let isWeekend: Bool

    init(_ date: CalendarDate, calendar: Calendar, locale: Locale) {
        self.date = date
        self.start = date.startDate(in: calendar)
        self.label = self.start.formatted(calendar.formatStyle(.dateTime.day()).locale(locale))
        self.accessibilityLabel = self.start
            .formatted(calendar.formatStyle(.dateTime.weekday(.wide).month(.wide).day()).locale(locale))
        self.isWeekend = calendar.isDateInWeekend(self.start)
    }
}

/// Month grids are recomputed on every `Month` update otherwise: about 200
/// calendar and formatting calls per month. Views re-render far more often than
/// the calendar or locale change, so this cache turns that into one lookup.
@MainActor
enum GridCache {
    private struct Key: Hashable {
        let month: CalendarMonth
        let calendar: Calendar
        let locale: Locale
    }

    private static var grids: [Key: [GridDay]] = [:]
    /// Enough for paging back and forth across a few years.
    private static let capacity = 64

    static func days(for month: CalendarMonth, calendar: Calendar, locale: Locale) -> [GridDay] {
        let key = Key(month: month, calendar: calendar, locale: locale)
        if let days = grids[key] {
            return days
        }
        let days = month.gridDays(in: calendar).map { GridDay($0, calendar: calendar, locale: locale) }
        if self.grids.count >= self.capacity {
            self.grids.removeAll(keepingCapacity: true)
        }
        self.grids[key] = days
        return days
    }
}
