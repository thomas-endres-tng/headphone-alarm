import Foundation
import Observation

/// Executes `RingMachine` effects through the ports for all ring sources (alarms, timers).
/// Contains no decisions of its own.
@MainActor
@Observable
public final class RingController {
    public private(set) var state = RingState()
    /// Diagnostics hook: every reduction with the route it was based on and the resulting effects.
    @ObservationIgnored public var onDecision: (@MainActor (RingEvent, AudioRoute, [RingEffect]) -> Void)?

    @ObservationIgnored private let sources: [RingSource]
    @ObservationIgnored private let settings: SettingsStore
    @ObservationIgnored private let routes: RouteMonitor
    @ObservationIgnored private let scheduler: AlarmScheduling
    @ObservationIgnored private let tonePlayer: TonePlaying
    @ObservationIgnored private let vibrator: Vibrating
    @ObservationIgnored private let deviceVolume: DeviceVolumeReading
    @ObservationIgnored private let systemVolume: SystemVolumeControlling
    /// Device volume before we raised it for the current occurrence.
    @ObservationIgnored private var volumeToRestore: Double?
    @ObservationIgnored private let notifier: RingNotifying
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
        deviceVolume: DeviceVolumeReading,
        systemVolume: SystemVolumeControlling,
        notifier: RingNotifying,
        sleeper: @escaping Sleeper,
        now: @escaping @Sendable () -> Date
    ) {
        self.sources = sources
        self.settings = settings
        self.routes = routes
        self.scheduler = scheduler
        self.tonePlayer = tonePlayer
        self.vibrator = vibrator
        self.deviceVolume = deviceVolume
        self.systemVolume = systemVolume
        self.notifier = notifier
        self.sleeper = sleeper
        self.now = now
    }

    /// Subscribes to route, settings and system alarm changes and remembers the current devices.
    public func start() {
        lastSystemSnapshot = scheduler.systemAlarms()
        routes.refresh()
        settings.remember(routes.route, at: now())
        routes.onChange { [weak self] route in
            guard let self else { return }
            settings.remember(route, at: now())
            handle(.environmentChanged)
        }
        settings.onChange { [weak self] in self?.handle(.environmentChanged) }
        scheduler.observe { [weak self] snapshot in self?.systemAlarmsChanged(snapshot) }
        notifier.observe { [weak self] id, action in self?.intentPerformed(id, stop: action == .stop) }
    }

    /// Label, kind and sound of whatever is ringing now.
    public var ringingInfo: RingInfo? {
        state.ringing.flatMap { info(for: $0.request.alarmID) }
    }

    public var ringingOutcome: RingOutcome? { state.ringing?.outcome }

    public func stop() { handle(.stopRequested) }
    public func snooze() { handle(.snoozeRequested) }

    /// An alarm or timer is due — from AlarmKit (`hasSystemAlert`) or the safety-net watcher.
    public func alarmDue(_ id: UUID, occurrence: Date? = nil, hasSystemAlert: Bool = false) {
        let info = info(for: id)
        let request = RingRequest(
            alarmID: id,
            kind: info?.kind ?? .alarm,
            sound: info?.sound ?? .tone(.default),
            canSnooze: info?.hasSecondaryAction ?? true,
            occurrence: occurrence ?? now(),
            hasSystemAlert: hasSystemAlert
        )
        handle(.alarmDue(request))
    }

    private func info(for id: UUID) -> RingInfo? {
        sources.lazy.compactMap { $0.ringInfo(for: id) }.first
    }

    public func handle(_ event: RingEvent) {
        routes.refresh()
        let env = RingEnvironment(route: routes.route, settings: settings.settings)
        let effects = RingMachine.reduce(&state, event, env)
        onDecision?(event, env.route, effects)
        effects.forEach(perform)
        restoreVolumeIfDone()
    }

    /// Restore only when the occurrence is over, not on intermediate route flips.
    private func restoreVolumeIfDone() {
        guard !state.isRinging, let volume = volumeToRestore else { return }
        volumeToRestore = nil
        _ = systemVolume.setSystemVolume(volume)
    }

    private func gainForTone() -> Double {
        let target = settings.settings.alarmVolume
        let current = deviceVolume.outputVolume
        let plan = AlarmVolume.plan(target: target, deviceVolume: current)
        guard let raised = plan.systemVolume else { return plan.gain }
        if volumeToRestore == nil { volumeToRestore = current }
        return systemVolume.setSystemVolume(raised)
            ? plan.gain
            : AlarmVolume.boostGain(target: target, deviceVolume: current)
    }

    private func systemAlarmsChanged(_ snapshot: [UUID: SystemAlarmState]) {
        let result = SystemAlarmTransitions.events(from: lastSystemSnapshot, to: snapshot)
        lastSystemSnapshot = snapshot
        result.events.forEach(handle)
        result.due.forEach { alarmDue($0, hasSystemAlert: true) }
    }

    private func perform(_ effect: RingEffect) {
        switch effect {
        case .playTone(let tone, let output):
            tonePlayer.play(tone, on: output, loop: true, duration: nil, volume: gainForTone())
        case .stopTone: tonePlayer.stop()
        case .startVibration: vibrator.start()
        case .stopVibration: vibrator.stop()
        case .scheduleAutoStop(let id): scheduleAutoStop(id)
        case .cancelAutoStop:
            autoStopTask?.cancel()
            autoStopTask = nil
        case .stopSystemAlarm(let id), .releaseSystemAlert(let id): scheduler.stop(id)
        case .snoozeSystemAlarm(let id): scheduler.snooze(id)
        case .showRingingNotification(let id): showNotification(id)
        case .hideRingingNotification: notifier.hide()
        case .alarmFinished(let id): sources.forEach { $0.finished(id) }
        case .alarmSnoozed(let id, let needsReschedule): sources.forEach { $0.snoozed(id, needsReschedule: needsReschedule) }
        }
    }

    private func showNotification(_ id: UUID) {
        let info = info(for: id)
        let kind = info?.kind ?? .alarm
        notifier.show(
            id: id,
            title: info?.label ?? Alarm.Defaults.label,
            secondaryAction: (info?.hasSecondaryAction ?? true) ? kind.secondaryActionTitle : nil
        )
    }

    /// Stop/Snooze from the notification, the iOS alarm screen (App Intent) or elsewhere.
    public func intentPerformed(_ id: UUID, stop: Bool) {
        if state.ringing?.request.alarmID == id {
            handle(stop ? .stopRequested : .snoozeRequested)
        } else {
            handle(stop ? .systemStopped(id) : .systemSnoozed(id))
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
