//
//  CalendarDayStyle.swift
//
//  Copyright © 2024 Noah Kamara.
//

import SwiftUI

/// The appearance of every ``Day`` in a view hierarchy.
///
/// Works like `ButtonStyle`: the style receives the day's state and its default
/// parts, and decides how to draw them.
///
/// ```swift
/// struct SquareDayStyle: CalendarDayStyle {
///     func makeBody(configuration: Configuration) -> some View {
///         configuration.label
///             .frame(maxWidth: .infinity, minHeight: 44)
///             .background(configuration.isSelected ? Color.accentColor : .clear)
///             .overlay(alignment: .bottom) { configuration.decoration }
///     }
/// }
///
/// Month().calendarDayStyle(SquareDayStyle())
/// ```
@MainActor @preconcurrency
public protocol CalendarDayStyle {
    associatedtype Body: View
    typealias Configuration = CalendarDayStyleConfiguration

    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

/// The state and default parts of a day, passed to ``CalendarDayStyle/makeBody(configuration:)``.
public struct CalendarDayStyleConfiguration {
    /// The day number, formatted for the environment locale and calendar.
    public struct Label: View {
        let text: String
        public var body: some View {
            Text(self.text)
        }
    }

    /// The content passed to ``Day/init(_:decoration:)``, such as event dots.
    public struct Decoration: View {
        let content: AnyView
        public var body: some View {
            self.content
        }
    }

    public let date: CalendarDate
    public let label: Label
    public let decoration: Decoration
    public let isToday: Bool
    public let isSelected: Bool
    /// `false` for the leading and trailing days a month grid borrows from neighboring months.
    public let isInDisplayedMonth: Bool
    public let isWeekend: Bool
    public let isDisabled: Bool
}

/// The default day style: a circular selection highlight, today in the tint
/// color, and the decoration below the number.
public struct AutomaticCalendarDayStyle: CalendarDayStyle {
    public nonisolated init() {}

    // This body is built once per visible day, so it uses as few modifiers as
    // possible: one font, one opacity (on the decoration only; dimmed labels use
    // a lighter foreground instead), and no width frame (Month adds one per cell).
    public func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 3) {
            configuration.label
                .font(.body.weight(configuration.isToday ? .semibold : .regular).monospacedDigit())
                .foregroundStyle(self.foreground(configuration))
                .frame(width: 36, height: 36)
                .background {
                    if configuration.isSelected {
                        Circle().fill(configuration.isToday ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                    }
                }
            configuration.decoration
                .frame(height: 6)
                .opacity(self.decorationOpacity(configuration))
        }
    }

    private func foreground(_ configuration: Configuration) -> AnyShapeStyle {
        if configuration.isSelected {
            return AnyShapeStyle(.background)
        }
        if configuration.isDisabled {
            return AnyShapeStyle(.quaternary)
        }
        if configuration.isToday {
            return AnyShapeStyle(.tint)
        }
        if !configuration.isInDisplayedMonth {
            return AnyShapeStyle(.tertiary)
        }
        return configuration.isWeekend ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary)
    }

    private func decorationOpacity(_ configuration: Configuration) -> Double {
        (configuration.isInDisplayedMonth ? 1 : 0.4) * (configuration.isDisabled ? 0.35 : 1)
    }
}

public extension CalendarDayStyle where Self == AutomaticCalendarDayStyle {
    static var automatic: Self {
        AutomaticCalendarDayStyle()
    }
}

public extension View {
    /// Sets the style for days within this view.
    func calendarDayStyle(_ style: some CalendarDayStyle) -> some View {
        environment(\.calendarDayStyle, style)
    }
}
