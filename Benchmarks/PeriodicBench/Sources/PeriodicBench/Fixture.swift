//
//  Fixture.swift
//
//  Copyright © 2024 Noah Kamara.
//

import Periodic
import SwiftUI

/// Counters bumped from view bodies. Main-thread only.
enum Probe {
    nonisolated(unsafe) static var dayBodies = 0
    nonisolated(unsafe) static var decorationBodies = 0
}

struct FixtureEvent: Identifiable, Equatable {
    let id: Int
    let color: Color
}

/// All fixture state, so the harness can drive it the way an app would.
@Observable @MainActor
final class FixtureModel {
    var selection: CalendarDate?
    var month = CalendarMonth(year: 2026, month: 12)
    var visible: DateInterval?
    var events: [CalendarDate: [FixtureEvent]] = [:]
    var isShown = true
    /// State the calendar doesn't use. Changing it shouldn't re-render days.
    var tick = 0
    var seed = 0

    func loadEvents(calendar: Calendar) {
        guard let visible else { return }
        self.events = Self.makeEvents(in: visible, seed: self.seed, calendar: calendar)
    }

    /// Deterministic 0–3 events per day, varying with `seed`.
    static func makeEvents(in interval: DateInterval, seed: Int, calendar: Calendar) -> [CalendarDate: [FixtureEvent]] {
        let palette: [Color] = [.blue, .orange, .green, .pink]
        var result: [CalendarDate: [FixtureEvent]] = [:]
        var day = CalendarDate(interval.start, in: calendar)
        let end = CalendarDate(interval.end, in: calendar)
        var id = 0
        while day < end {
            let count = (day.day * 7 + day.month + seed) % 4
            result[day] = (0..<count).map { index in
                id += 1
                return FixtureEvent(id: id, color: palette[(index + day.day) % palette.count])
            }
            day = day.adding(days: 1, in: calendar)
        }
        return result
    }
}

/// Representative usage: title, weekday row, month grid with event dots,
/// a disabled-date rule, a selection, and data loaded per visible range.
struct FixtureView: View {
    @Bindable var model: FixtureModel
    @Environment(\.calendar) private var calendar

    var body: some View {
        VStack(spacing: 12) {
            Text("tick \(self.model.tick)")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)

            if self.model.isShown {
                CalendarView(
                    selection: self.$model.selection,
                    displayedMonth: self.$model.month,
                    visibleRange: self.$model.visible
                ) {
                    MonthTitle()
                        .font(.title2.bold())
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                    WeekdaySymbols()
                    Month { day in
                        Day(day) {
                            EventDots(events: self.model.events[day] ?? [])
                        }
                        .accessibilityValue("\(self.model.events[day]?.count ?? 0) events")
                    }
                }
                .calendarDayStyle(CountingDayStyle())
                .calendarDateDisabled { $0.day == 13 }
            }
            Spacer(minLength: 0)
        }
        .padding()
        .onChange(of: self.model.visible) { self.model.loadEvents(calendar: self.calendar) }
    }
}

struct EventDots: View {
    let events: [FixtureEvent]

    var body: some View {
        let _ = Probe.decorationBodies += 1
        HStack(spacing: 2) {
            ForEach(self.events) { event in
                Circle().fill(event.color).frame(width: 5, height: 5)
            }
        }
    }
}

/// The default style, plus a counter so the harness can see how many days re-render.
struct CountingDayStyle: CalendarDayStyle {
    func makeBody(configuration: Configuration) -> some View {
        let _ = Probe.dayBodies += 1
        AutomaticCalendarDayStyle().makeBody(configuration: configuration)
    }
}
