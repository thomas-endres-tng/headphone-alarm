import Foundation

public struct CountdownTimer: Identifiable, Codable, Hashable, Sendable {
    public enum State: Codable, Hashable, Sendable {
        case running(endDate: Date)
        case paused(remaining: TimeInterval)
    }

    public let id: UUID
    public var duration: TimeInterval
    public var label: String
    public var sound: AlarmSound
    public var state: State

    public init(id: UUID = UUID(), duration: TimeInterval, label: String, sound: AlarmSound, state: State) {
        self.id = id
        self.duration = duration
        self.label = label
        self.sound = sound
        self.state = state
    }

    public var isRunning: Bool {
        if case .running = state { return true }
        return false
    }

    public func remaining(at now: Date) -> TimeInterval {
        switch state {
        case .running(let endDate): max(0, endDate.timeIntervalSince(now))
        case .paused(let remaining): remaining
        }
    }

    /// Fraction of the duration still remaining (1 → just started, 0 → done).
    public func progress(at now: Date) -> Double {
        duration > 0 ? remaining(at: now) / duration : 0
    }

    public mutating func pause(at now: Date) {
        guard isRunning else { return }
        state = .paused(remaining: remaining(at: now))
    }

    public mutating func resume(at now: Date) {
        guard case .paused(let remaining) = state else { return }
        state = .running(endDate: now.addingTimeInterval(remaining))
    }

    /// "Repeat" after the timer ended: the full duration again.
    public mutating func restart(at now: Date) {
        state = .running(endDate: now.addingTimeInterval(duration))
    }
}

public struct RecentTimer: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var duration: TimeInterval
    public var label: String
    public var sound: AlarmSound

    public init(id: UUID = UUID(), duration: TimeInterval, label: String, sound: AlarmSound) {
        self.id = id
        self.duration = duration
        self.label = label
        self.sound = sound
    }

    public static let maximumCount = 10

    /// Newest first, merging entries with the same duration and label.
    public static func inserting(_ recent: RecentTimer, into list: [RecentTimer]) -> [RecentTimer] {
        let others = list.filter { !($0.duration == recent.duration && $0.label == recent.label) }
        return Array(([recent] + others).prefix(maximumCount))
    }
}

public struct TimerDuration: Hashable, Sendable {
    public var hours: Int
    public var minutes: Int
    public var seconds: Int

    public init(hours: Int = 0, minutes: Int = 0, seconds: Int = 0) {
        self.hours = hours
        self.minutes = minutes
        self.seconds = seconds
    }

    public static let `default` = TimerDuration(minutes: 15)

    public var interval: TimeInterval { TimeInterval(hours * 3600 + minutes * 60 + seconds) }
    public var isZero: Bool { interval == 0 }
}
