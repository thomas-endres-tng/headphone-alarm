import Foundation

/// Computes when an alarm rings next, in the calendar's time zone.
public struct NextOccurrence: Sendable {
    private let calendar: Calendar

    public init(calendar: Calendar = .autoupdatingCurrent) {
        self.calendar = calendar
    }

    /// The first instant strictly after `now` matching the time and repeat days.
    /// Non-repeating alarms ring at the next matching time (today or tomorrow).
    public func date(for time: AlarmTime, repeatDays: Set<Weekday>, after now: Date) -> Date? {
        guard !repeatDays.isEmpty else {
            return next(matching: components(time, weekday: nil), after: now)
        }
        return repeatDays
            .compactMap { next(matching: components(time, weekday: $0), after: now) }
            .min()
    }

    public func date(for alarm: Alarm, after now: Date) -> Date? {
        date(for: alarm.time, repeatDays: alarm.repeatDays, after: now)
    }

    private func components(_ time: AlarmTime, weekday: Weekday?) -> DateComponents {
        DateComponents(hour: time.hour, minute: time.minute, second: 0, weekday: weekday?.rawValue)
    }

    private func next(matching components: DateComponents, after now: Date) -> Date? {
        // `.nextTime` makes a time skipped by a DST jump ring at the first valid instant after it.
        calendar.nextDate(after: now, matching: components, matchingPolicy: .nextTime)
    }
}
