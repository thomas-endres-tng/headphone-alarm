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
        for (id, state) in old {
            switch (state, new[id]) {
            case (.alerting, .countdown), (.alerting, .paused):
                events.append(.systemSnoozed(id))
            case (.alerting, .scheduled), (.alerting, nil), (.countdown, .scheduled), (.countdown, nil):
                // Includes a snooze countdown ended from the Lock Screen: buttons there may run
                // outside the app, so a vanished alarm is how we learn about Stop.
                events.append(.systemStopped(id))
            default:
                continue
            }
        }
        return (due.sorted { $0.uuidString < $1.uuidString }, events)
    }
}
