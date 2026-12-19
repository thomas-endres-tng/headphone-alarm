import Foundation

/// Day of the week using `Calendar` numbering (Sunday = 1 … Saturday = 7).
public enum Weekday: Int, Codable, CaseIterable, Comparable, Sendable {
    case sunday = 1, monday, tuesday, wednesday, thursday, friday, saturday

    public static let workdays: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
    public static let weekend: Set<Weekday> = [.saturday, .sunday]

    public static func < (lhs: Weekday, rhs: Weekday) -> Bool { lhs.rawValue < rhs.rawValue }

    /// All weekdays ordered starting with the calendar's first weekday (e.g. Monday in Germany).
    public static func ordered(for calendar: Calendar) -> [Weekday] {
        let all = Weekday.allCases
        let start = all.firstIndex { $0.rawValue == calendar.firstWeekday } ?? 0
        return Array(all[start...] + all[..<start])
    }
}

public struct AlarmTime: Codable, Hashable, Comparable, Sendable {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }

    public init(date: Date, calendar: Calendar) {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        self.init(hour: components.hour ?? 0, minute: components.minute ?? 0)
    }

    public static func < (lhs: AlarmTime, rhs: AlarmTime) -> Bool {
        (lhs.hour, lhs.minute) < (rhs.hour, rhs.minute)
    }
}

/// Original tones bundled with the app (Apple's ringtones are not available to third-party apps).
public enum Tone: String, Codable, CaseIterable, Sendable {
    case beacon, chimes, classic, harp, pulse, sunrise

    public static let `default`: Tone = .beacon

    public var displayName: String { rawValue.capitalized }
    public var fileName: String { "\(rawValue).caf" }
}

public enum AlarmSound: Codable, Hashable, Sendable {
    case tone(Tone)
    case none

    public var displayName: String {
        switch self {
        case .tone(let tone): tone.displayName
        case .none: "None"
        }
    }
}

public struct SnoozeSetting: Codable, Hashable, Sendable {
    public static let allowedMinutes = 1...15

    public var isEnabled: Bool
    public var minutes: Int

    public init(isEnabled: Bool = true, minutes: Int = Alarm.Defaults.snoozeMinutes) {
        self.isEnabled = isEnabled
        self.minutes = min(max(minutes, Self.allowedMinutes.lowerBound), Self.allowedMinutes.upperBound)
    }
}

/// A snooze after hand-off: a one-off system alarm with its own id (ring-handoff design D2).
public struct PendingSnooze: Codable, Hashable, Sendable {
    public var id: UUID
    public var fireDate: Date

    public init(id: UUID = UUID(), fireDate: Date) {
        self.id = id
        self.fireDate = fireDate
    }
}

public struct Alarm: Identifiable, Codable, Hashable, Sendable {
    public enum Defaults {
        public static let label = "Alarm"
        public static let snoozeMinutes = 9
    }

    public let id: UUID
    public var time: AlarmTime
    public var repeatDays: Set<Weekday>
    public var label: String
    public var sound: AlarmSound
    public var snooze: SnoozeSetting
    public var isEnabled: Bool
    /// For one-time alarms: the instant it was scheduled to ring. Used to detect, after a
    /// relaunch, that it already rang while the app was not running.
    public var scheduledFireDate: Date?
    public var pendingSnooze: PendingSnooze?

    public init(
        id: UUID = UUID(),
        time: AlarmTime,
        repeatDays: Set<Weekday> = [],
        label: String = Defaults.label,
        sound: AlarmSound = .tone(.default),
        snooze: SnoozeSetting = SnoozeSetting(),
        isEnabled: Bool = true,
        scheduledFireDate: Date? = nil,
        pendingSnooze: PendingSnooze? = nil
    ) {
        self.id = id
        self.time = time
        self.repeatDays = repeatDays
        self.label = label
        self.sound = sound
        self.snooze = snooze
        self.isEnabled = isEnabled
        self.scheduledFireDate = scheduledFireDate
        self.pendingSnooze = pendingSnooze
    }

    public var isRepeating: Bool { !repeatDays.isEmpty }

    /// The label shown to the user; an empty label falls back to "Alarm" like the stock app.
    public var displayLabel: String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Defaults.label : trimmed
    }
}
