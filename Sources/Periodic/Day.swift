//
//  Day.swift
//
//  Copyright © 2024 Noah Kamara.
//

import SwiftUI

/// A single day cell, drawn with the environment ``CalendarDayStyle``.
///
/// Use it from a ``Month`` day builder to add a decoration while keeping the
/// standard look and selection behavior:
///
/// ```swift
/// Month { day in
///     Day(day) {
///         HStack(spacing: 2) {
///             ForEach(events[day] ?? []) { Circle().fill($0.color).frame(width: 5) }
///         }
///     }
///     .accessibilityValue("\(events[day]?.count ?? 0) events")
/// }
/// ```
///
/// Inside a ``CalendarView`` with a selection, tapping a day selects it.
public struct Day<Decoration: View>: View {
    private let date: CalendarDate
    private let decoration: Decoration

    @EnvironmentCalendar private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.calendarDayStyle) private var style
    @Environment(\.calendarSelection) private var selection
    @Environment(\.calendarDayContext) private var context

    public init(_ date: CalendarDate, @ViewBuilder decoration: () -> Decoration) {
        self.date = date
        self.decoration = decoration()
    }

    public var body: some View {
        let context = context ?? standaloneContext
        let isSelected = self.selection?.isSelected(self.date) ?? false

        let configuration = CalendarDayStyleConfiguration(
            date: date,
            label: .init(text: context.label),
            decoration: .init(content: AnyView(self.decoration)),
            isToday: context.isToday,
            isSelected: isSelected,
            isInDisplayedMonth: context.isInDisplayedMonth,
            isWeekend: context.isWeekend,
            isDisabled: context.isDisabled
        )
        let isDisabled = context.isDisabled

        var traits: AccessibilityTraits = self.selection == nil ? [] : .isButton
        if isSelected {
            traits.formUnion(.isSelected)
        }

        // A tap gesture rather than a Button: Button's machinery (style
        // resolution, large-content viewer, action modifiers) was a large share of
        // the cost of building a month. VoiceOver activates the tap gesture, and
        // the .isButton trait keeps the cell announced as a button.
        return AnyView(self.style.makeBody(configuration: configuration))
            .contentShape(.rect)
            .onTapGesture {
                self.selection?.select(self.date)
            }
            .disabled(isDisabled)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(context.accessibilityLabel)
            .accessibilityAddTraits(traits)
    }
}

extension Day {
    /// Used when the day isn't inside a ``Month``, which normally provides this.
    private var standaloneContext: DayContext {
        let day = GridDay(date, calendar: calendar, locale: locale)
        return DayContext(
            label: day.label,
            accessibilityLabel: day.accessibilityLabel,
            isToday: self.date == .today(in: self.calendar),
            isWeekend: day.isWeekend,
            isDisabled: false,
            isInDisplayedMonth: true
        )
    }
}

public extension Day where Decoration == EmptyView {
    init(_ date: CalendarDate) {
        self.init(date) { EmptyView() }
    }
}
