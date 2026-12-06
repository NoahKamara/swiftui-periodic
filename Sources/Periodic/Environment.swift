//
//  Environment.swift
//
//  Copyright © 2024 Noah Kamara.
//

import SwiftUI

extension EnvironmentValues {
    @Entry var calendarSelection: SelectionCoordinator? = nil
    /// The month a ``Month`` grid or ``MonthTitle`` shows when not given one explicitly.
    @Entry public var displayedMonth: CalendarMonth? = nil
    /// Read only by ``Month``, which evaluates it per cell into a ``DayContext``.
    /// Closures can't be compared, so any view reading this re-renders whenever
    /// an ancestor re-creates the closure. Keeping it out of `Day` limits that to
    /// one `Month` body instead of every visible day.
    @Entry var calendarDateDisabled: ((CalendarDate) -> Bool)? = nil
    @Entry var calendarDayContext: DayContext? = nil
    @Entry var calendarDayStyle: any CalendarDayStyle = AutomaticCalendarDayStyle()
}

/// Per-cell state a ``Month`` computes for each ``Day``.
///
/// Plain values, so SwiftUI can tell when a cell's state is unchanged and skip
/// re-rendering that `Day`.
struct DayContext: Equatable {
    var label: String
    var accessibilityLabel: String
    var isToday: Bool
    var isWeekend: Bool
    var isDisabled: Bool
    var isInDisplayedMonth: Bool
}

/// The environment calendar with the environment time zone applied.
///
/// Reads only those two keys, so views using it don't re-render when unrelated
/// environment values change (as they would with `@Environment(\.self)`).
@propertyWrapper
struct EnvironmentCalendar: DynamicProperty {
    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone

    var wrappedValue: Calendar {
        var calendar = calendar
        calendar.timeZone = self.timeZone
        return calendar
    }
}

public extension View {
    /// Disables selection of days for which `isDisabled` returns `true`.
    ///
    /// ```swift
    /// CalendarView(selection: $date) { Month() }
    ///     .calendarDateDisabled { $0 < .today() }
    /// ```
    func calendarDateDisabled(_ isDisabled: @escaping (CalendarDate) -> Bool) -> some View {
        environment(\.calendarDateDisabled, isDisabled)
    }
}

extension Calendar {
    /// `style` set to format in this calendar and its time zone, so labels match the grid.
    func formatStyle(_ style: Date.FormatStyle) -> Date.FormatStyle {
        var style = style
        style.calendar = self
        style.timeZone = timeZone
        return style
    }
}
