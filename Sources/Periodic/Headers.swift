import SwiftUI

/// A row of weekday symbols aligned with the columns of a ``Month`` grid.
public struct WeekdaySymbols: View {
    public enum Width: Sendable {
        /// "M", "T", "W"
        case narrow
        /// "Mon", "Tue", "Wed"
        case abbreviated
    }

    private let width: Width

    @EnvironmentCalendar private var calendar

    public init(_ width: Width = .abbreviated) {
        self.width = width
    }

    public var body: some View {
        let symbols = switch width {
        case .narrow: calendar.veryShortStandaloneWeekdaySymbols
        case .abbreviated: calendar.shortStandaloneWeekdaySymbols
        }
        // Symbols start on Sunday; rotate so the first column is the calendar's first weekday.
        let offset = calendar.firstWeekday - 1
        let ordered = Array(symbols[offset...] + symbols[..<offset])

        HStack(spacing: 0) {
            ForEach(ordered.indices, id: \.self) { index in
                Text(ordered[index])
                    .font(.caption.weight(.semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The name and year of the displayed month, e.g. "December 2026".
public struct MonthTitle: View {
    private let month: CalendarMonth?

    @EnvironmentCalendar private var calendar
    @Environment(\.displayedMonth) private var displayedMonth

    public init(_ month: CalendarMonth? = nil) {
        self.month = month
    }

    public var body: some View {
        let month = month ?? displayedMonth ?? .current(in: calendar)
        Text(month.firstDay.startDate(in: calendar), format: calendar.formatStyle(.dateTime.month(.wide).year()))
            .accessibilityAddTraits(.isHeader)
    }
}
