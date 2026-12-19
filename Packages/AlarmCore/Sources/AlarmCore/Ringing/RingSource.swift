import Foundation

public enum RingKind: Hashable, Sendable {
    case alarm, timer

    /// Title of the secondary button: alarms snooze, timers repeat.
    public var secondaryActionTitle: String {
        switch self {
        case .alarm: "Snooze"
        case .timer: "Repeat"
        }
    }
}

public struct RingInfo: Hashable, Sendable {
    public var kind: RingKind
    public var label: String
    public var sound: AlarmSound
    public var hasSecondaryAction: Bool

    public init(kind: RingKind, label: String, sound: AlarmSound, hasSecondaryAction: Bool) {
        self.kind = kind
        self.label = label
        self.sound = sound
        self.hasSecondaryAction = hasSecondaryAction
    }
}

/// Something that can ring (alarms, timers). Owns the follow-up of an occurrence.
@MainActor
public protocol RingSource: AnyObject {
    func ringInfo(for id: UUID) -> RingInfo?
    /// The occurrence ended with Stop (or auto-stop / Do Nothing).
    func finished(_ id: UUID)
    /// Snooze (alarm) or Repeat (timer) was chosen. With `needsReschedule` the system alarm was
    /// handed off, so the source must schedule the next ring with the system itself.
    func snoozed(_ id: UUID, needsReschedule: Bool)
}

/// Something with upcoming due dates, watched by the safety-net `DueAlarmWatcher`.
@MainActor
public protocol DueSource: AnyObject {
    func upcomingDue(after now: Date) -> [(id: UUID, date: Date)]
    func onChange(_ handler: @escaping @MainActor () -> Void)
}
