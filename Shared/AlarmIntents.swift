import AlarmKit
import AppIntents
import Foundation

extension Notification.Name {
    /// Posted in the app process when Stop/Snooze was tapped in system UI, so audio stops
    /// immediately instead of waiting for the next `alarmUpdates` snapshot.
    static let alarmIntentPerformed = Notification.Name("HeadphoneAlarm.alarmIntentPerformed")
}

enum AlarmIntentAction: String {
    case stop, snooze
}

/// Runs in the app process when "Stop" is tapped on the lock screen / Dynamic Island.
struct StopAlarmIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop"
    static let isDiscoverable = false

    @Parameter(title: "Alarm ID") var alarmID: String

    init(alarmID: UUID) { self.alarmID = alarmID.uuidString }
    init() { alarmID = "" }

    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: alarmID) else { return .result() }
        try AlarmManager.shared.stop(id: id)
        await MainActor.run { post(.stop, id) }
        return .result()
    }
}

/// Runs in the app process when "Snooze" is tapped.
struct SnoozeAlarmIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Snooze"
    static let isDiscoverable = false

    @Parameter(title: "Alarm ID") var alarmID: String

    init(alarmID: UUID) { self.alarmID = alarmID.uuidString }
    init() { alarmID = "" }

    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: alarmID) else { return .result() }
        try AlarmManager.shared.countdown(id: id)
        await MainActor.run { post(.snooze, id) }
        return .result()
    }
}

@MainActor
private func post(_ action: AlarmIntentAction, _ id: UUID) {
    NotificationCenter.default.post(
        name: .alarmIntentPerformed, object: nil,
        userInfo: ["action": action.rawValue, "id": id]
    )
}
