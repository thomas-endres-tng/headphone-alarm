import Foundation

/// Formats repeat rules with the same wording as the stock iOS Clock app.
public struct RepeatSummary: Sendable {
    private let calendar: Calendar

    public init(calendar: Calendar = .autoupdatingCurrent) {
        self.calendar = calendar
    }

    /// Text for the "Repeat" row in the alarm editor, e.g. "Never", "Weekdays", "Mon Wed".
    public func text(for days: Set<Weekday>) -> String {
        switch days {
        case []: "Never"
        case Set(Weekday.allCases): "Every day"
        case Weekday.workdays: "Weekdays"
        case Weekday.weekend: "Weekends"
        default:
            if days.count == 1, let day = days.first {
                "Every \(fullName(of: day))"
            } else {
                Weekday.ordered(for: calendar)
                    .filter(days.contains)
                    .map(shortName(of:))
                    .joined(separator: " ")
            }
        }
    }

    /// Subtitle of an alarm row, e.g. "Alarm", "Gym, weekdays", "Alarm, Mon Wed".
    public func subtitle(label: String, days: Set<Weekday>) -> String {
        guard !days.isEmpty else { return label }
        return "\(label), \(listCased(text(for: days)))"
    }

    /// Entry in the Repeat picker, e.g. "Every Monday".
    public func pickerTitle(for day: Weekday) -> String {
        "Every \(fullName(of: day))"
    }

    public func fullName(of day: Weekday) -> String {
        calendar.weekdaySymbols[day.rawValue - 1]
    }

    public func shortName(of day: Weekday) -> String {
        calendar.shortWeekdaySymbols[day.rawValue - 1]
    }

    /// iOS lower-cases the first word of summary phrases in the list ("every day", "weekdays")
    /// but keeps day names capitalised ("every Monday", "Mon Wed").
    private func listCased(_ text: String) -> String {
        guard let first = text.split(separator: " ").first else { return text }
        let phrases: Set<Substring> = ["Every", "Weekdays", "Weekends"]
        guard phrases.contains(first) else { return text }
        return first.lowercased() + text.dropFirst(first.count)
    }
}
