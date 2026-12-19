import Foundation

/// Platform-neutral mirror of AlarmKit's `Alarm.State`.
public enum SystemAlarmState: Hashable, Sendable {
    case scheduled, countdown, paused, alerting
}

/// Turns two consecutive snapshots of system alarms into ring events.
public enum SystemAlarmTransitions {
    public static func events(
        from old: [UUID: SystemAlarmState],
        to new: [UUID: SystemAlarmState]
    ) -> (due: [UUID], events: [RingEvent]) {
        var due: [UUID] = []
        var events: [RingEvent] = []
        for (id, state) in new where state == .alerting && old[id] != .alerting {
            due.append(id)
        }
        for (id, state) in old where state == .alerting {
            switch new[id] {
            case .alerting: continue
            case .countdown, .paused: events.append(.systemSnoozed(id))
            case .scheduled, nil: events.append(.systemStopped(id))
            }
        }
        return (due.sorted { $0.uuidString < $1.uuidString }, events)
    }
}
