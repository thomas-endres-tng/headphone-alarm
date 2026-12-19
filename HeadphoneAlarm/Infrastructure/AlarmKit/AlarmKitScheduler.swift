import AlarmCore
import AlarmKit
import SwiftUI

/// AlarmKit adapter. Alarms are always scheduled with the silent sound: audible output is
/// produced by the app itself, only on headphones (AGENTS.md non-negotiable 2).
@MainActor
final class AlarmKitScheduler: AlarmScheduling, TimerScheduling {
    nonisolated static let silentSound = "silence.caf"

    private let manager = AlarmManager.shared
    private var observation: Task<Void, Never>?

    var authorization: AlarmAuthorization { Self.map(manager.authorizationState) }

    func requestAuthorization() async -> AlarmAuthorization {
        do { return Self.map(try await Self.requestSystemAuthorization()) } catch { return .denied }
    }

    func systemAlarms() -> [UUID: SystemAlarmState] {
        // `alarms` only throws when not authorised, which equals "no system alarms".
        Self.snapshot((try? manager.alarms) ?? [])
    }

    func schedule(_ alarm: AlarmCore.Alarm) async throws(AlarmSchedulingError) {
        guard manager.authorizationState == .authorized else { throw .notAuthorized }
        cancel(alarm.id)
        do {
            try await Self.scheduleOnSystem(alarm)
            Log.event(.alarmKit, "scheduled alarm \(alarm.id.uuidString.prefix(8))")
        } catch AlarmManager.AlarmError.maximumLimitReached {
            Log.event(.alarmKit, "limit reached")
            throw .limitReached
        } catch {
            Log.event(.alarmKit, "schedule failed: \(String(describing: error))")
            throw .failed(error.localizedDescription)
        }
    }

    func cancel(_ id: UUID) {
        do {
            try manager.cancel(id: id)
            Log.event(.alarmKit, "cancelled \(id.uuidString.prefix(8))")
        } catch {
            // Cancelling an alarm the system does not know is not an error for us — but log it.
            Log.event(.alarmKit, "cancel \(id.uuidString.prefix(8)) failed: \(String(describing: error))")
        }
    }

    func scheduleSnooze(id: UUID, for alarm: AlarmCore.Alarm, at date: Date) async throws(AlarmSchedulingError) {
        guard manager.authorizationState == .authorized else { throw .notAuthorized }
        do {
            try await Self.scheduleSnoozeOnSystem(id: id, alarm: alarm, at: date)
            Log.event(.alarmKit, "scheduled snooze \(id.uuidString.prefix(8)) for \(alarm.id.uuidString.prefix(8)) at \(date)")
        } catch AlarmManager.AlarmError.maximumLimitReached {
            Log.event(.alarmKit, "limit reached")
            throw .limitReached
        } catch {
            Log.event(.alarmKit, "snooze schedule failed: \(String(describing: error))")
            throw .failed(error.localizedDescription)
        }
    }

    func stop(_ id: UUID) {
        Log.event(.alarmKit, "stop/release \(id.uuidString.prefix(8))")
        // Already stopped (e.g. via lock screen) is fine.
        try? manager.stop(id: id)
    }

    func snooze(_ id: UUID) {
        do {
            try manager.countdown(id: id)
            Log.event(.alarmKit, "snooze \(id.uuidString.prefix(8))")
        } catch {
            Log.event(.alarmKit, "snooze \(id.uuidString.prefix(8)) failed: \(String(describing: error))")
        }
    }

    func scheduleTimer(_ timer: CountdownTimer, remaining: TimeInterval) async throws(AlarmSchedulingError) {
        guard manager.authorizationState == .authorized else { throw .notAuthorized }
        cancelTimer(timer.id)
        do {
            try await Self.scheduleTimerOnSystem(timer, remaining: remaining)
            Log.event(.alarmKit, "scheduled timer \(timer.id.uuidString.prefix(8))")
        } catch AlarmManager.AlarmError.maximumLimitReached {
            Log.event(.alarmKit, "limit reached")
            throw .limitReached
        } catch {
            Log.event(.alarmKit, "timer schedule failed: \(String(describing: error))")
            throw .failed(error.localizedDescription)
        }
    }

    func pauseTimer(_ id: UUID) {
        // Fails only if the timer already ended; the local state is authoritative for display.
        try? manager.pause(id: id)
    }

    func resumeTimer(_ id: UUID) {
        // See pauseTimer.
        try? manager.resume(id: id)
    }

    func cancelTimer(_ id: UUID) { cancel(id) }

    func observe(_ handler: @escaping @MainActor ([UUID: SystemAlarmState]) -> Void) {
        observation?.cancel()
        observation = Task { [manager] in
            for await alarms in manager.alarmUpdates {
                let snapshot = Self.snapshot(alarms)
                Log.event(.alarmKit, "system alarms: \(snapshot.map { "\($0.key.uuidString.prefix(8))=\($0.value)" }.sorted().joined(separator: ", "))")
                handler(snapshot)
            }
        }
    }

    // AlarmManager and its configuration are not Sendable: create and use them off the main actor.
    nonisolated private static func requestSystemAuthorization() async throws -> AlarmManager.AuthorizationState {
        try await AlarmManager.shared.requestAuthorization()
    }

    nonisolated private static func scheduleSnoozeOnSystem(id: UUID, alarm: AlarmCore.Alarm, at date: Date) async throws {
        _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration(for: alarm, schedule: .fixed(date)))
    }

    nonisolated private static func scheduleOnSystem(_ alarm: AlarmCore.Alarm) async throws {
        _ = try await AlarmManager.shared.schedule(id: alarm.id, configuration: configuration(for: alarm))
    }

    nonisolated private static func scheduleTimerOnSystem(_ timer: CountdownTimer, remaining: TimeInterval) async throws {
        _ = try await AlarmManager.shared.schedule(id: timer.id, configuration: timerConfiguration(for: timer, remaining: remaining))
    }

    /// Stock timer alert: label, "Stop" and "Repeat" (restarts the full duration).
    nonisolated private static func timerConfiguration(
        for timer: CountdownTimer, remaining: TimeInterval
    ) -> AlarmManager.AlarmConfiguration<HeadphoneAlarmMetadata> {
        let alert = AlarmPresentation.Alert(
            title: LocalizedStringResource(stringLiteral: timer.displayLabel),
            stopButton: AlarmButton(text: "Stop", textColor: .white, systemImageName: "stop.fill"),
            secondaryButton: AlarmButton(text: "Repeat", textColor: .white, systemImageName: "repeat"),
            secondaryButtonBehavior: .countdown
        )
        let presentation = AlarmPresentation(
            alert: alert,
            countdown: AlarmPresentation.Countdown(title: LocalizedStringResource(stringLiteral: timer.displayLabel)),
            paused: AlarmPresentation.Paused(
                title: "Paused",
                resumeButton: AlarmButton(text: "Resume", textColor: .green, systemImageName: "play.fill")
            )
        )
        return AlarmManager.AlarmConfiguration(
            countdownDuration: .init(preAlert: remaining, postAlert: timer.duration),
            attributes: AlarmAttributes(
                presentation: presentation,
                metadata: HeadphoneAlarmMetadata(label: timer.displayLabel),
                tintColor: .orange
            ),
            stopIntent: StopAlarmIntent(alarmID: timer.id),
            secondaryIntent: SnoozeAlarmIntent(alarmID: timer.id),
            sound: .named(silentSound)
        )
    }

    nonisolated private static func configuration(
        for alarm: AlarmCore.Alarm,
        schedule: AlarmKit.Alarm.Schedule? = nil
    ) -> AlarmManager.AlarmConfiguration<HeadphoneAlarmMetadata> {
        let snooze = alarm.snooze.isEnabled
        let alert = AlarmPresentation.Alert(
            title: LocalizedStringResource(stringLiteral: alarm.displayLabel),
            stopButton: AlarmButton(text: "Stop", textColor: .white, systemImageName: "stop.fill"),
            secondaryButton: snooze ? AlarmButton(text: "Snooze", textColor: .white, systemImageName: "zzz") : nil,
            secondaryButtonBehavior: snooze ? .countdown : nil
        )
        let presentation = AlarmPresentation(
            alert: alert,
            countdown: snooze ? AlarmPresentation.Countdown(title: "Snoozing") : nil
        )
        let attributes = AlarmAttributes(
            presentation: presentation,
            metadata: HeadphoneAlarmMetadata(label: alarm.displayLabel),
            tintColor: .orange
        )
        return AlarmManager.AlarmConfiguration(
            countdownDuration: snooze ? .init(preAlert: nil, postAlert: TimeInterval(alarm.snooze.minutes * 60)) : nil,
            schedule: schedule ?? .relative(.init(time: .init(hour: alarm.time.hour, minute: alarm.time.minute), repeats: recurrence(alarm))),
            attributes: attributes,
            stopIntent: StopAlarmIntent(alarmID: alarm.id),
            secondaryIntent: snooze ? SnoozeAlarmIntent(alarmID: alarm.id) : nil,
            sound: .named(Self.silentSound)
        )
    }

    nonisolated private static func recurrence(_ alarm: AlarmCore.Alarm) -> AlarmKit.Alarm.Schedule.Relative.Recurrence {
        guard alarm.isRepeating else { return .never }
        return .weekly(alarm.repeatDays.sorted().map(Self.localeWeekday))
    }

    nonisolated private static func localeWeekday(_ day: Weekday) -> Locale.Weekday {
        switch day {
        case .sunday: .sunday
        case .monday: .monday
        case .tuesday: .tuesday
        case .wednesday: .wednesday
        case .thursday: .thursday
        case .friday: .friday
        case .saturday: .saturday
        }
    }

    private static func snapshot(_ alarms: [AlarmKit.Alarm]) -> [UUID: SystemAlarmState] {
        Dictionary(uniqueKeysWithValues: alarms.map { ($0.id, map($0.state)) })
    }

    private static func map(_ state: AlarmKit.Alarm.State) -> SystemAlarmState {
        switch state {
        case .scheduled: .scheduled
        case .countdown: .countdown
        case .paused: .paused
        case .alerting: .alerting
        @unknown default: .scheduled
        }
    }

    private static func map(_ state: AlarmManager.AuthorizationState) -> AlarmAuthorization {
        switch state {
        case .authorized: .authorized
        case .denied: .denied
        case .notDetermined: .notDetermined
        @unknown default: .notDetermined
        }
    }
}
