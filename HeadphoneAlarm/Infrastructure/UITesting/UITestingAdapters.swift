import AlarmCore
import Foundation

/// In-memory adapters used with the `-ui-testing` launch argument (design.md D8):
/// no permissions, no real audio, deterministic route.
enum UITestingAdapters {
    @MainActor
    final class AlarmStorage: AlarmRepository {
        private var alarms: [Alarm]
        init(_ alarms: [Alarm]) { self.alarms = alarms }
        func load() throws -> [Alarm] { alarms }
        func save(_ alarms: [Alarm]) throws { self.alarms = alarms }
    }

    @MainActor
    final class SettingsStorage: SettingsRepository {
        private var settings: AlarmSettings
        init(_ settings: AlarmSettings) { self.settings = settings }
        func load() -> AlarmSettings { settings }
        func save(_ settings: AlarmSettings) { self.settings = settings }
    }

    @MainActor
    final class KeyValues: KeyValueStoring {
        private var values: [String: Data] = [:]
        func data(forKey key: String) -> Data? { values[key] }
        func set(_ data: Data?, forKey key: String) { values[key] = data }
    }

    @MainActor
    final class Scheduler: AlarmScheduling, TimerScheduling {
        var authorization: AlarmAuthorization = .authorized
        private var system: [UUID: SystemAlarmState] = [:]
        func requestAuthorization() async -> AlarmAuthorization { .authorized }
        func systemAlarms() -> [UUID: SystemAlarmState] { system }
        func schedule(_ alarm: Alarm) async throws(AlarmSchedulingError) { system[alarm.id] = .scheduled }
        func cancel(_ id: UUID) { system[id] = nil }
        func stop(_ id: UUID) {}
        func snooze(_ id: UUID) {}
        func scheduleSnooze(id: UUID, for alarm: Alarm, at date: Date) async throws(AlarmSchedulingError) { system[id] = .scheduled }
        func observe(_ handler: @escaping @MainActor ([UUID: SystemAlarmState]) -> Void) {}
        func scheduleTimer(_ timer: CountdownTimer, remaining: TimeInterval) async throws(AlarmSchedulingError) {
            system[timer.id] = .countdown
        }
        func pauseTimer(_ id: UUID) {}
        func resumeTimer(_ id: UUID) {}
        func cancelTimer(_ id: UUID) { system[id] = nil }
    }

    @MainActor
    final class Route: AudioRouteProviding {
        let currentRoute: AudioRoute
        init(_ route: AudioRoute) { currentRoute = route }
        func observe(_ handler: @escaping @MainActor (AudioRoute) -> Void) {}
    }

    @MainActor
    final class Silent: TonePlaying, Vibrating, KeepAliveControlling, RingNotifying, DeviceVolumeReading, SystemVolumeControlling {
        let outputVolume = 0.5
        func setSystemVolume(_ volume: Double) -> Bool { false }
        func play(_ tone: Tone, on output: AudioOutput, loop: Bool, duration: Duration?, volume: Double) {}
        func requestAuthorization() async {}
        func show(id: UUID, title: String, secondaryAction: String?) {}
        func hide() {}
        func observe(_ handler: @escaping @MainActor (UUID, RingNotificationAction) -> Void) {}
        func stop() {}
        func start() {}
        func setActive(_ active: Bool) -> Bool { true }
    }

    static let airPods = AudioOutput(uid: "demo-airpods", name: "AirPods Pro", kind: .bluetoothA2DP)
    static let sony = AudioOutput(uid: "demo-sony", name: "WH-1000XM5", kind: .bluetoothA2DP)
    static let wired = AudioOutput(uid: "demo-wired", name: "Headphones", kind: .wiredHeadphones)
    static let jbl = AudioOutput(uid: "demo-jbl", name: "JBL Flip 6", kind: .bluetoothA2DP)

    static func demoAlarms() -> [Alarm] {
        [
            Alarm(time: AlarmTime(hour: 6, minute: 30), repeatDays: Weekday.workdays, label: "Wake Up"),
            Alarm(time: AlarmTime(hour: 7, minute: 45), repeatDays: Weekday.weekend, sound: .tone(.sunrise), isEnabled: false),
            Alarm(time: AlarmTime(hour: 14, minute: 0), label: "Power Nap", sound: .tone(.harp), snooze: SnoozeSetting(minutes: 5)),
        ]
    }

    /// Running stopwatch with three laps, two timers (one paused) and recents.
    @MainActor
    static func seedDemoState(_ keyValues: KeyValueStoring, now: Date) {
        var stopwatch = StopwatchState()
        stopwatch.start(at: now.addingTimeInterval(-95.37))
        stopwatch.lap(at: now.addingTimeInterval(-65.12))
        stopwatch.lap(at: now.addingTimeInterval(-41.88))
        stopwatch.lap(at: now.addingTimeInterval(-9.5))
        keyValues.setValue(stopwatch, forKey: StopwatchModel.storageKey)
        keyValues.setValue([
            CountdownTimer(duration: 600, label: "Pasta", sound: .tone(.chimes), state: .running(endDate: now.addingTimeInterval(431))),
            CountdownTimer(duration: 1500, label: "", sound: .tone(.beacon), state: .paused(remaining: 1137)),
        ], forKey: TimerStore.Keys.timers)
        keyValues.setValue([
            RecentTimer(duration: 600, label: "Pasta", sound: .tone(.chimes)),
            RecentTimer(duration: 1500, label: "", sound: .tone(.beacon)),
            RecentTimer(duration: 180, label: "Tea", sound: .tone(.harp)),
        ], forKey: TimerStore.Keys.recents)
    }

    static func demoSettings() -> AlarmSettings {
        let now = Date()
        return AlarmSettings(
            selection: DeviceSelection(anyHeadphones: false, devices: [airPods.uid, jbl.uid]),
            fallback: .vibrateOnly,
            knownDevices: [
                KnownDevice(output: airPods, lastSeen: now),
                KnownDevice(output: jbl, lastSeen: now.addingTimeInterval(-1800)),
                KnownDevice(output: sony, lastSeen: now.addingTimeInterval(-3600)),
                KnownDevice(output: wired, lastSeen: now.addingTimeInterval(-7200)),
            ]
        )
    }
}
