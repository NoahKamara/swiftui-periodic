import SwiftUI

/// A grid of the days in one month: 6 weeks, starting on the calendar's first weekday.
///
/// Inside a ``CalendarView`` the month comes from the page being shown. Pass a
/// month explicitly to use the grid on its own, for example in a year overview.
///
/// ```swift
/// Month()                      // default day cells
/// Month { day in Day(day) { dots(for: day) } }
/// Month(CalendarMonth(year: 2027, month: 2))
/// ```
public struct Month<DayContent: View>: View {
    private let month: CalendarMonth?
    private let dayContent: (CalendarDate) -> DayContent

    @EnvironmentCalendar private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.displayedMonth) private var displayedMonth
    @Environment(\.calendarDateDisabled) private var dateDisabled

    public init(_ month: CalendarMonth? = nil, @ViewBuilder day: @escaping (CalendarDate) -> DayContent) {
        self.month = month
        self.dayContent = day
    }

    public var body: some View {
        let month = month ?? displayedMonth ?? .current(in: calendar)
        let days = GridCache.days(for: month, calendar: calendar, locale: locale)
        let today = CalendarDate.today(in: calendar)

        Grid(horizontalSpacing: 0, verticalSpacing: 4) {
            ForEach(0..<days.count / 7, id: \.self) { week in
                GridRow {
                    ForEach(days[week * 7 ..< week * 7 + 7], id: \.date) { day in
                        dayContent(day.date)
                            .frame(maxWidth: .infinity)
                            .environment(\.calendarDayContext, DayContext(
                                label: day.label,
                                accessibilityLabel: day.accessibilityLabel,
                                isToday: day.date == today,
                                isWeekend: day.isWeekend,
                                isDisabled: dateDisabled?(day.date) ?? false,
                                isInDisplayedMonth: month.contains(day.date)
                            ))
                    }
                }
            }
        }
        .environment(\.displayedMonth, month)
    }
}

extension Month where DayContent == Day<EmptyView> {
    public init(_ month: CalendarMonth? = nil) {
        self.init(month) { Day($0) }
    }
}
