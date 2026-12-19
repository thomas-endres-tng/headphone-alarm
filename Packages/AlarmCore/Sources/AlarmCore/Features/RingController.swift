import Foundation
import Observation

/// Executes `RingMachine` effects through the ports for all ring sources (alarms, timers).
/// Contains no decisions of its own.
@MainActor
@Observable
public final class RingController {
    public private(set) var state = RingState()

    @ObservationIgnored private let sources: [RingSource]
    @ObservationIgnored private let settings: SettingsStore
    @ObservationIgnored private let routes: RouteMonitor
    @ObservationIgnored private let scheduler: AlarmScheduling
    @ObservationIgnored private let tonePlayer: TonePlaying
    @ObservationIgnored private let vibrator: Vibrating
    @ObservationIgnored private let sleeper: Sleeper
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private var autoStopTask: Task<Void, Never>?
    @ObservationIgnored private var lastSystemSnapshot: [UUID: SystemAlarmState] = [:]

    public init(
        sources: [RingSource],
        settings: SettingsStore,
        routes: RouteMonitor,
        scheduler: AlarmScheduling,
        tonePlayer: TonePlaying,
        vibrator: Vibrating,
        sleeper: @escaping Sleeper,
        now: @escaping @Sendable () -> Date
    ) {
        self.sources = sources
        self.settings = settings
        self.routes = routes
        self.scheduler = scheduler
        self.tonePlayer = tonePlayer
        self.vibrator = vibrator
        self.sleeper = sleeper
        self.now = now
    }

    /// Subscribes to route, settings and system alarm changes.
    public func start() {
        lastSystemSnapshot = scheduler.systemAlarms()
        routes.onChange { [weak self] route in
            guard let self else { return }
            settings.remember(route, at: now())
            handle(.environmentChanged)
        }
        settings.onChange { [weak self] in self?.handle(.environmentChanged) }
        scheduler.observe { [weak self] snapshot in self?.systemAlarmsChanged(snapshot) }
    }

    /// Label, kind and sound of whatever is ringing now.
    public var ringingInfo: RingInfo? {
        state.ringing.flatMap { info(for: $0.request.alarmID) }
    }

    public var ringingOutcome: RingOutcome? { state.ringing?.outcome }

    public func stop() { handle(.stopRequested) }
    public func snooze() { handle(.snoozeRequested) }

    /// An alarm or timer is due (from AlarmKit or the safety-net watcher).
    public func alarmDue(_ id: UUID, occurrence: Date? = nil) {
        let info = info(for: id)
        let request = RingRequest(
            alarmID: id,
            kind: info?.kind ?? .alarm,
            sound: info?.sound ?? .tone(.default),
            canSnooze: info?.hasSecondaryAction ?? true,
            occurrence: occurrence ?? now()
        )
        handle(.alarmDue(request))
    }

    private func info(for id: UUID) -> RingInfo? {
        sources.lazy.compactMap { $0.ringInfo(for: id) }.first
    }

    public func handle(_ event: RingEvent) {
        let env = RingEnvironment(route: routes.route, settings: settings.settings)
        let effects = RingMachine.reduce(&state, event, env)
        effects.forEach(perform)
    }

    private func systemAlarmsChanged(_ snapshot: [UUID: SystemAlarmState]) {
        let result = SystemAlarmTransitions.events(from: lastSystemSnapshot, to: snapshot)
        lastSystemSnapshot = snapshot
        result.events.forEach(handle)
        result.due.forEach { alarmDue($0) }
    }

    private func perform(_ effect: RingEffect) {
        switch effect {
        case .playTone(let tone, let output): tonePlayer.play(tone, on: output, loop: true, duration: nil)
        case .stopTone: tonePlayer.stop()
        case .startVibration: vibrator.start()
        case .stopVibration: vibrator.stop()
        case .scheduleAutoStop(let id): scheduleAutoStop(id)
        case .cancelAutoStop:
            autoStopTask?.cancel()
            autoStopTask = nil
        case .stopSystemAlarm(let id): scheduler.stop(id)
        case .snoozeSystemAlarm(let id): scheduler.snooze(id)
        case .alarmFinished(let id): sources.forEach { $0.finished(id) }
        case .alarmSnoozed(let id): sources.forEach { $0.snoozed(id) }
        }
    }

    private func scheduleAutoStop(_ id: UUID) {
        autoStopTask?.cancel()
        let sleeper = sleeper
        autoStopTask = Task { [weak self] in
            do { try await sleeper(RingingConstants.autoStopAfter) } catch { return }
            self?.handle(.autoStopElapsed(id))
        }
    }
}
