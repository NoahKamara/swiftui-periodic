//
//  Selection.swift
//
//  Copyright © 2024 Noah Kamara.
//

import Observation
import SwiftUI

/// The selection binding a ``CalendarView`` was created with.
enum SelectionBinding {
    case single(Binding<CalendarDate?>)
    case multiple(Binding<Set<CalendarDate>>)

    var selectedDates: Set<CalendarDate> {
        switch self {
        case .single(let binding): binding.wrappedValue.map { [$0] } ?? []
        case .multiple(let binding): binding.wrappedValue
        }
    }

    func select(_ date: CalendarDate) {
        switch self {
        case .single(let binding):
            binding.wrappedValue = date
        case .multiple(let binding):
            if binding.wrappedValue.contains(date) {
                binding.wrappedValue.remove(date)
            } else {
                binding.wrappedValue.insert(date)
            }
        }
    }
}

/// Shares selection with day views so that a change re-renders only the days
/// whose state changed.
///
/// Each day observes its own flag rather than the whole selection, so selecting
/// a day invalidates two `Day` views (old and new) instead of every visible day.
/// The coordinator lives in `@State`, so its identity, and therefore the
/// environment value holding it, is stable across `CalendarView` updates.
@MainActor
final class SelectionCoordinator {
    /// The latest binding, refreshed on every `CalendarView` update.
    var binding: SelectionBinding?

    private var selected: Set<CalendarDate> = []
    private var flags: [CalendarDate: Flag] = [:]

    @Observable
    final class Flag {
        var isSelected: Bool
        init(isSelected: Bool) {
            self.isSelected = isSelected
        }
    }

    /// Reading this from a view body makes the view depend on `date` only.
    func isSelected(_ date: CalendarDate) -> Bool {
        if let flag = flags[date] {
            return flag.isSelected
        }
        let flag = Flag(isSelected: selected.contains(date))
        self.flags[date] = flag
        return flag.isSelected
    }

    func select(_ date: CalendarDate) {
        self.binding?.select(date)
    }

    /// Flips the flags of days whose selection state changed.
    func sync(_ newValue: Set<CalendarDate>) {
        guard newValue != self.selected else { return }
        for date in self.selected.symmetricDifference(newValue) {
            self.flags[date]?.isSelected = newValue.contains(date)
        }
        self.selected = newValue
    }
}

/// Watches the selection binding and syncs the coordinator. A separate view, so
/// that reading the binding doesn't make `CalendarView`'s body depend on it.
struct SelectionSync: View {
    let binding: SelectionBinding
    let coordinator: SelectionCoordinator

    var body: some View {
        // Keep the coordinator writing through the newest binding. Runs whenever
        // CalendarView passes a new one.
        let _ = self.coordinator.binding = self.binding
        Color.clear
            .onChange(of: self.binding.selectedDates, initial: true) { _, dates in
                self.coordinator.sync(dates)
            }
    }
}
