//
//  CalendarView.swift
//
//  Copyright © 2024 Noah Kamara.
//

import SwiftUI

/// A paged calendar that owns selection, the displayed month, and the visible
/// date range, and shares them with the components inside it.
///
/// The content builder describes one page. It runs once per month, with
/// ``Month``, ``MonthTitle``, and similar components reading that month from
/// the environment:
///
/// ```swift
/// @State private var selection: CalendarDate?
/// @State private var visible: DateInterval?
/// @State private var events: [CalendarDate: [Event]] = [:]
///
/// CalendarView(selection: $selection, visibleRange: $visible) {
///     MonthTitle().font(.title2.bold())
///     WeekdaySymbols()
///     Month { day in
///         Day(day) { EventDots(events[day] ?? []) }
///     }
/// }
/// .task(id: visible) {
///     guard let visible else { return }
///     events = await store.events(in: visible)
/// }
/// ```
///
/// The calendar never loads data itself. It reports the range on screen
/// through `visibleRange`, so you can fetch a whole month in one request.
public struct CalendarView<Content: View>: View {
    private let selection: SelectionBinding?
    private let displayedMonthBinding: Binding<CalendarMonth>?
    private let visibleRange: Binding<DateInterval?>?
    private let content: () -> Content

    /// The page the scroll view is on, as a month offset from `anchor`. Drives everything else.
    @State private var page: Int? = 0
    /// The month at page 0. Moves when the displayed month is set beyond the page range.
    @State private var anchor: CalendarMonth
    @State private var selectionCoordinator = SelectionCoordinator()

    @EnvironmentCalendar private var calendar

    private init(
        selection: SelectionBinding?,
        displayedMonth: Binding<CalendarMonth>?,
        visibleRange: Binding<DateInterval?>?,
        content: @escaping () -> Content
    ) {
        self.selection = selection
        self.displayedMonthBinding = displayedMonth
        self.visibleRange = visibleRange
        self.content = content
        _anchor = State(initialValue: displayedMonth?.wrappedValue ?? .current())
    }

    /// A calendar where tapping a day selects it.
    ///
    /// - Parameters:
    ///   - selection: The selected day.
    ///   - displayedMonth: The month on screen. Set it to page programmatically,
    ///     e.g. for a "Today" button. Omit it to let the calendar manage paging.
    ///   - visibleRange: Updated with the span of dates on screen, including
    ///     leading and trailing days from neighboring months.
    public init(
        selection: Binding<CalendarDate?>,
        displayedMonth: Binding<CalendarMonth>? = nil,
        visibleRange: Binding<DateInterval?>? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(
            selection: .single(selection),
            displayedMonth: displayedMonth,
            visibleRange: visibleRange,
            content: content
        )
    }

    /// A calendar where tapping a day toggles it in a set of selected days.
    public init(
        selection: Binding<Set<CalendarDate>>,
        displayedMonth: Binding<CalendarMonth>? = nil,
        visibleRange: Binding<DateInterval?>? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(
            selection: .multiple(selection),
            displayedMonth: displayedMonth,
            visibleRange: visibleRange,
            content: content
        )
    }

    /// A calendar without selection, for display only.
    public init(
        displayedMonth: Binding<CalendarMonth>? = nil,
        visibleRange: Binding<DateInterval?>? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(selection: nil, displayedMonth: displayedMonth, visibleRange: visibleRange, content: content)
    }

    /// How many pages to lay out on each side of `anchor`. Pages are lazy and
    /// keyed by offset, so only pages on screen compute their month.
    private static var pageRadius: Int {
        120
    }

    public var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: 0) {
                ForEach(-Self.pageRadius...Self.pageRadius, id: \.self) { offset in
                    VStack(spacing: 8) {
                        self.content()
                    }
                    .environment(\.displayedMonth, self.anchor.adding(months: offset, in: self.calendar))
                    .containerRelativeFrame(.horizontal)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: self.$page)
        .scrollIndicators(.hidden)
        .background {
            if let selection {
                SelectionSync(binding: selection, coordinator: self.selectionCoordinator)
            }
        }
        .environment(\.calendarSelection, self.selection == nil ? nil : self.selectionCoordinator)
        .onAppear { self.publish(self.page) }
        .onChange(of: self.page) { _, page in self.publish(page) }
        .onChange(of: self.displayedMonthBinding?.wrappedValue) { _, month in
            if let month {
                self.show(month)
            }
        }
    }

    private func month(at page: Int) -> CalendarMonth {
        self.anchor.adding(months: page, in: self.calendar)
    }

    /// Pages to `month`, re-centering the page range first if it's out of reach.
    private func show(_ month: CalendarMonth) {
        let offset = month.months(from: self.anchor, in: self.calendar)
        guard offset != self.page else { return }
        if abs(offset) > Self.pageRadius {
            self.anchor = month
            self.page = 0
        } else {
            withAnimation { self.page = offset }
        }
    }

    /// Reports the page on screen to the caller's bindings.
    private func publish(_ page: Int?) {
        guard let page else { return }
        let month = month(at: page)
        if let displayedMonthBinding, displayedMonthBinding.wrappedValue != month {
            displayedMonthBinding.wrappedValue = month
        }
        if let visibleRange {
            let interval = month.gridInterval(in: self.calendar)
            if visibleRange.wrappedValue != interval {
                visibleRange.wrappedValue = interval
            }
        }
    }
}
