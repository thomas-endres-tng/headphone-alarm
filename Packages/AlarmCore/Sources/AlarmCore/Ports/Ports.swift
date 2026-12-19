import Foundation

@MainActor
public protocol AlarmRepository: AnyObject {
    func load() throws -> [Alarm]
    func save(_ alarms: [Alarm]) throws
}

@MainActor
public protocol SettingsRepository: AnyObject {
    func load() -> AlarmSettings
    func save(_ settings: AlarmSettings)
}

public enum AlarmAuthorization: Sendable {
    case notDetermined, denied, authorized
}

public enum AlarmSchedulingError: Error, Equatable {
    case notAuthorized
    case limitReached
    case failed(String)
}

/// System alarm service (AlarmKit in production).
@MainActor
public protocol AlarmScheduling: AnyObject {
    var authorization: AlarmAuthorization { get }
    func requestAuthorization() async -> AlarmAuthorization
    /// Alarms the system currently knows about, with their state.
    func systemAlarms() -> [UUID: SystemAlarmState]
    func schedule(_ alarm: Alarm) async throws(AlarmSchedulingError)
    /// One-off system alarm for a snooze after hand-off (ring-handoff design D2).
    func scheduleSnooze(id: UUID, for alarm: Alarm, at date: Date) async throws(AlarmSchedulingError)
    func cancel(_ id: UUID)
    func stop(_ id: UUID)
    func snooze(_ id: UUID)
    /// Called with the full snapshot whenever system alarms change.
    func observe(_ handler: @escaping @MainActor ([UUID: SystemAlarmState]) -> Void)
}

@MainActor
public protocol AudioRouteProviding: AnyObject {
    var currentRoute: AudioRoute { get }
    func observe(_ handler: @escaping @MainActor (AudioRoute) -> Void)
}

/// Plays bundled tones. Implementations MUST refuse to play on non-headphone routes and stop
/// synchronously when the headphones disappear (AGENTS.md non-negotiables 1 and 3).
@MainActor
public protocol TonePlaying: AnyObject {
    /// `volume`: gain on top of the device volume; > 1 amplifies (see `AlarmVolume`).
    func play(_ tone: Tone, on output: AudioOutput, loop: Bool, duration: Duration?, volume: Double)
    func stop()
}

/// Current output volume of the device (0…1).
@MainActor
public protocol DeviceVolumeReading: AnyObject {
    var outputVolume: Double { get }
}

/// Sets the device's output volume. iOS has no public API for this; the adapter uses an
/// unofficial workaround (alarm-volume design D1b) and reports failure instead of throwing.
@MainActor
public protocol SystemVolumeControlling: AnyObject {
    /// Returns false if the volume could not be set.
    func setSystemVolume(_ volume: Double) -> Bool
}

@MainActor
public protocol Vibrating: AnyObject {
    func start()
    func stop()
}

/// Keeps the app alive in the background with an inaudible audio session.
@MainActor
public protocol KeepAliveControlling: AnyObject {
    /// Returns `false` if the session could not be activated.
    @discardableResult func setActive(_ active: Bool) -> Bool
}

/// Countdown timers in the system alarm service (AlarmKit in production).
@MainActor
public protocol TimerScheduling: AnyObject {
    func scheduleTimer(_ timer: CountdownTimer, remaining: TimeInterval) async throws(AlarmSchedulingError)
    func pauseTimer(_ id: UUID)
    func resumeTimer(_ id: UUID)
    func cancelTimer(_ id: UUID)
}

public enum RingNotificationAction: Sendable {
    case stop
    /// Snooze (alarm) or Repeat (timer).
    case secondary
}

/// Lock Screen notification while the app rings itself after a hand-off.
@MainActor
public protocol RingNotifying: AnyObject {
    func requestAuthorization() async
    func show(id: UUID, title: String, secondaryAction: String?)
    func hide()
    func observe(_ handler: @escaping @MainActor (UUID, RingNotificationAction) -> Void)
}

/// Small persistent key-value storage (UserDefaults in production).
@MainActor
public protocol KeyValueStoring: AnyObject {
    func data(forKey key: String) -> Data?
    func set(_ data: Data?, forKey key: String)
}

extension KeyValueStoring {
    /// Decoding failures fall back to `nil`: stored UI state is never worth crashing for.
    public func value<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    public func setValue<T: Encodable>(_ value: T, forKey key: String) {
        set(try? JSONEncoder().encode(value), forKey: key)
    }
}

/// Sleeps for a duration; injected so timers are testable.
public typealias Sleeper = @Sendable (Duration) async throws -> Void
