//
//  Previews.swift
//
//  Copyright © 2024 Noah Kamara.
//

#if DEBUG
import SwiftUI

// MARK: - Demo data

private struct DemoEvent: Identifiable {
    let id = UUID()
    let color: Color
}

/// Stands in for a real store: returns a few events per day for any range.
private func loadDemoEvents(in interval: DateInterval, calendar: Calendar) async -> [CalendarDate: [DemoEvent]] {
    try? await Task.sleep(for: .milliseconds(200))
    let palette: [Color] = [.blue, .orange, .green, .pink]
    var result: [CalendarDate: [DemoEvent]] = [:]
    var day = CalendarDate(interval.start, in: calendar)
    let end = CalendarDate(interval.end, in: calendar)
    while day < end {
        let count = (day.day * 7 + day.month) % 4
        result[day] = (0..<count).map { palette[($0 + day.day) % palette.count] }.map(DemoEvent.init(color:))
        day = day.adding(days: 1, in: calendar)
    }
    return result
}

// MARK: - The API from the design sketch

private struct EventCalendarDemo: View {
    @State private var selection: CalendarDate?
    @State private var month = CalendarMonth.current()
    @State private var visible: DateInterval?
    @State private var events: [CalendarDate: [DemoEvent]] = [:]
    @Environment(\.calendar) private var calendar

    var body: some View {
        VStack(alignment: .leading) {
            CalendarView(selection: self.$selection, displayedMonth: self.$month, visibleRange: self.$visible) {
                MonthTitle()
                    .font(.title2.bold())
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                WeekdaySymbols()
                Month { day in
                    Day(day) {
                        HStack(spacing: 2) {
                            ForEach(self.events[day] ?? []) { event in
                                Circle().fill(event.color).frame(width: 5, height: 5)
                            }
                        }
                    }
                    .accessibilityValue("\(self.events[day]?.count ?? 0) events")
                }
            }
            .task(id: self.visible) {
                guard let visible else { return }
                self.events = await loadDemoEvents(in: visible, calendar: self.calendar)
            }

            HStack {
                Button("Today") {
                    self.month = .current()
                    self.selection = .today()
                }
                Spacer()
                Text(self.selection.map { "\($0.year)-\($0.month)-\($0.day)" } ?? "No selection")
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
    }
}

#Preview("Events") {
    EventCalendarDemo()
}

// MARK: - Custom style

private struct SquareDayStyle: CalendarDayStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.monospacedDigit())
            .foregroundStyle(configuration.isSelected ? AnyShapeStyle(.white) : configuration
                .isInDisplayedMonth ? AnyShapeStyle(.primary) : AnyShapeStyle(.quaternary))
            .frame(maxWidth: .infinity, minHeight: 44)
            .background {
                RoundedRectangle(cornerRadius: 8)
                    .fill(configuration.isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.fill.quaternary))
                    .padding(2)
            }
            .overlay(alignment: .topTrailing) {
                if configuration.isToday {
                    Circle().fill(.red).frame(width: 6, height: 6).padding(6)
                }
            }
    }
}

#Preview("Custom style, multi-select, no past dates") {
    @Previewable @State var selection: Set<CalendarDate> = []

    CalendarView(selection: $selection) {
        MonthTitle().font(.headline)
        WeekdaySymbols(.narrow)
        Month()
    }
    .calendarDayStyle(SquareDayStyle())
    .calendarDateDisabled { $0 < .today() }
    .padding()
}

// MARK: - Components outside CalendarView

#Preview("Year overview") {
    let year = CalendarDate.today().year
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 24)], spacing: 24) {
            ForEach(1...12, id: \.self) { index in
                let month = CalendarMonth(year: year, month: index)
                VStack(alignment: .leading, spacing: 4) {
                    MonthTitle(month).font(.headline)
                    WeekdaySymbols(.narrow)
                    Month(month).font(.caption)
                }
            }
        }
        .padding()
    }
    .calendarDayStyle(SquareDayStyle())
    .frame(maxWidth: .infinity)
}
#endif
