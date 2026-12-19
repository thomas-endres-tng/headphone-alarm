import Foundation
@testable import AlarmCore

enum TestCalendar {
    /// Gregorian, Berlin time zone (has DST), Monday as first weekday, English names.
    static func berlin(firstWeekday: Int = 2) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        calendar.locale = Locale(identifier: "en_GB")
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    static func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int, calendar: Calendar = berlin()) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }
}

enum Outputs {
    static let airPods = AudioOutput(uid: "AA:BB:01", name: "AirPods Pro", kind: .bluetoothA2DP)
    static let sony = AudioOutput(uid: "AA:BB:02", name: "Sony WH-1000XM5", kind: .bluetoothA2DP)
    static let jbl = AudioOutput(uid: "AA:BB:03", name: "JBL Flip", kind: .bluetoothA2DP)
    static let wired = AudioOutput(uid: "Wired Headphones", name: "Headphones", kind: .wiredHeadphones)
    static let speaker = AudioOutput(uid: "Speaker", name: "Speaker", kind: .builtInSpeaker)
    static let airPlay = AudioOutput(uid: "AirPlay-1", name: "Living Room", kind: .airPlay)

    static func route(_ outputs: AudioOutput...) -> AudioRoute { AudioRoute(outputs: outputs) }
}

@MainActor
final class InMemoryAlarmRepository: AlarmRepository {
    var stored: [Alarm]
    init(_ alarms: [Alarm] = []) { stored = alarms }
    func load() throws -> [Alarm] { stored }
    func save(_ alarms: [Alarm]) throws { stored = alarms }
}

@MainActor
final class InMemorySettingsRepository: SettingsRepository {
    var stored: AlarmSettings
    init(_ settings: AlarmSettings = AlarmSettings()) { stored = settings }
    func load() -> AlarmSettings { stored }
    func save(_ settings: AlarmSettings) { stored = settings }
}

@MainActor
final class InMemoryKeyValueStore: KeyValueStoring {
    var values: [String: Data] = [:]
    func data(forKey key: String) -> Data? { values[key] }
    func set(_ data: Data?, forKey key: String) { values[key] = data }
}

@MainActor
final class FakeScheduler: AlarmScheduling, TimerScheduling {
    var authorization: AlarmAuthorization = .authorized
    var authorizationAfterRequest: AlarmAuthorization = .authorized
    var system: [UUID: SystemAlarmState] = [:]
    var scheduleError: AlarmSchedulingError?
    private(set) var calls: [String] = []
    private var handler: (@MainActor ([UUID: SystemAlarmState]) -> Void)?

    func requestAuthorization() async -> AlarmAuthorization {
        calls.append("requestAuthorization")
        authorization = authorizationAfterRequest
        return authorization
    }
    func systemAlarms() -> [UUID: SystemAlarmState] { system }
    func schedule(_ alarm: Alarm) async throws(AlarmSchedulingError) {
        if let scheduleError { throw scheduleError }
        calls.append("schedule \(alarm.id)")
        system[alarm.id] = .scheduled
    }
    func scheduleSnooze(id: UUID, for alarm: Alarm, at date: Date) async throws(AlarmSchedulingError) {
        if let scheduleError { throw scheduleError }
        calls.append("scheduleSnooze \(id) for \(alarm.id)")
        system[id] = .scheduled
    }
    func cancel(_ id: UUID) { calls.append("cancel \(id)"); system[id] = nil }
    func stop(_ id: UUID) { calls.append("stop \(id)") }
    func snooze(_ id: UUID) { calls.append("snooze \(id)") }
    func observe(_ handler: @escaping @MainActor ([UUID: SystemAlarmState]) -> Void) { self.handler = handler }

    func scheduleTimer(_ timer: CountdownTimer, remaining: TimeInterval) async throws(AlarmSchedulingError) {
        if let scheduleError { throw scheduleError }
        calls.append("scheduleTimer \(timer.id) \(Int(remaining))")
        system[timer.id] = .countdown
    }
    func pauseTimer(_ id: UUID) { calls.append("pause \(id)"); system[id] = .paused }
    func resumeTimer(_ id: UUID) { calls.append("resume \(id)"); system[id] = .countdown }
    func cancelTimer(_ id: UUID) { calls.append("cancelTimer \(id)"); system[id] = nil }

    func emit(_ snapshot: [UUID: SystemAlarmState]) {
        system = snapshot
        handler?(snapshot)
    }
}

@MainActor
final class FakeRouteProvider: AudioRouteProviding {
    var currentRoute: AudioRoute
    private var handler: (@MainActor (AudioRoute) -> Void)?
    init(_ route: AudioRoute = .speaker) { currentRoute = route }
    func observe(_ handler: @escaping @MainActor (AudioRoute) -> Void) { self.handler = handler }
    func change(to route: AudioRoute) {
        currentRoute = route
        handler?(route)
    }
}

@MainActor
final class FakeTonePlayer: TonePlaying {
    private(set) var played: [(tone: Tone, output: AudioOutput, loop: Bool, volume: Double)] = []
    private(set) var isPlaying = false
    func play(_ tone: Tone, on output: AudioOutput, loop: Bool, duration: Duration?, volume: Double) {
        played.append((tone, output, loop, volume))
        isPlaying = true
    }
    func stop() { isPlaying = false }
}

@MainActor
final class FakeVibrator: Vibrating {
    private(set) var isVibrating = false
    private(set) var startCount = 0
    func start() { isVibrating = true; startCount += 1 }
    func stop() { isVibrating = false }
}

@MainActor
final class FakeNotifier: RingNotifying {
    private(set) var shown: (id: UUID, title: String, secondaryAction: String?)?
    private var handler: (@MainActor (UUID, RingNotificationAction) -> Void)?
    func requestAuthorization() async {}
    func show(id: UUID, title: String, secondaryAction: String?) { shown = (id, title, secondaryAction) }
    func hide() { shown = nil }
    func observe(_ handler: @escaping @MainActor (UUID, RingNotificationAction) -> Void) { self.handler = handler }
    func tap(_ action: RingNotificationAction) { shown.map { handler?($0.id, action) } }
}

@MainActor
final class FakeDeviceVolume: DeviceVolumeReading, SystemVolumeControlling {
    var outputVolume: Double = 1
    var canSet = true
    private(set) var sets: [Double] = []
    func setSystemVolume(_ volume: Double) -> Bool {
        sets.append(volume)
        if canSet { outputVolume = volume }
        return canSet
    }
}

@MainActor
final class FakeKeepAlive: KeepAliveControlling {
    var succeeds = true
    private(set) var isActive = false
    func setActive(_ active: Bool) -> Bool {
        isActive = active && succeeds
        return succeeds
    }
}

/// Never returns unless cancelled — timers in tests fire only when triggered explicitly.
let foreverSleeper: Sleeper = { _ in
    while true { try await Task.sleep(for: .seconds(3600)) }
}

final class MutableNow: @unchecked Sendable {
    // Only mutated from the test's main actor; read by the code under test on the same actor.
    var value: Date
    init(_ value: Date) { self.value = value }
}

/// Wires the whole core with fakes.
@MainActor
struct World {
    let now: MutableNow
    let calendar = TestCalendar.berlin()
    let alarmRepository: InMemoryAlarmRepository
    let settingsRepository: InMemorySettingsRepository
    let scheduler = FakeScheduler()
    let routeProvider: FakeRouteProvider
    let player = FakeTonePlayer()
    let vibrator = FakeVibrator()
    let keepAlive = FakeKeepAlive()
    let deviceVolume = FakeDeviceVolume()
    let notifier = FakeNotifier()
    let keyValues = InMemoryKeyValueStore()
    let coordinator: KeepAliveCoordinator
    let alarms: AlarmStore
    let timers: TimerStore
    let settings: SettingsStore
    let routes: RouteMonitor
    let ring: RingController

    init(
        alarms initial: [Alarm] = [],
        settings: AlarmSettings = AlarmSettings(),
        route: AudioRoute = .speaker,
        now: Date = TestCalendar.date(2026, 12, 18, 6, 59)
    ) {
        let clock = MutableNow(now)
        self.now = clock
        alarmRepository = InMemoryAlarmRepository(initial)
        settingsRepository = InMemorySettingsRepository(settings)
        routeProvider = FakeRouteProvider(route)
        coordinator = KeepAliveCoordinator(keepAlive: keepAlive)
        alarms = AlarmStore(
            repository: alarmRepository, scheduler: scheduler, keepAlive: coordinator,
            calendar: calendar, now: { clock.value }
        )
        timers = TimerStore(storage: keyValues, scheduler: scheduler, keepAlive: coordinator, now: { clock.value })
        self.settings = SettingsStore(repository: settingsRepository)
        routes = RouteMonitor(provider: routeProvider)
        ring = RingController(
            sources: [alarms, timers], settings: self.settings, routes: routes, scheduler: scheduler,
            tonePlayer: player, vibrator: vibrator, deviceVolume: deviceVolume, systemVolume: deviceVolume, notifier: notifier, sleeper: foreverSleeper, now: { clock.value }
        )
        ring.start()
    }

    var previewer: TonePreviewer { TonePreviewer(routes: routes, settings: settings, player: player, deviceVolume: deviceVolume) }
}
