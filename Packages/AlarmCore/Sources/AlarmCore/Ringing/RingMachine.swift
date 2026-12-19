import Foundation

public enum RingingConstants {
    /// The stock alarm stops ringing on its own after 15 minutes.
    public static let autoStopAfter: Duration = .seconds(15 * 60)
    public static let vibrationInterval: Duration = .seconds(2)
    public static let testSoundDuration: Duration = .seconds(3)
    /// A due event this close to an already handled one is a duplicate (AlarmKit + watcher).
    /// Both normally arrive within seconds (watcher seen 3 s late on device); 60 s swallowed an
    /// alarm set one minute after the previous one (device log 2026-12-19 13:48).
    public static let duplicateWindow: TimeInterval = 20
}

/// What is needed to ring a specific alarm occurrence.
public struct RingRequest: Hashable, Sendable {
    public var alarmID: UUID
    public var kind: RingKind
    public var sound: AlarmSound
    public var canSnooze: Bool
    /// When the occurrence became due; deduplicates AlarmKit and the safety-net watcher.
    public var occurrence: Date
    /// The iOS alarm alert is on screen for this occurrence. While it is, iOS routes all audio
    /// to the speaker and interrupts the app (ring-handoff design D1).
    public var hasSystemAlert: Bool

    public init(
        alarmID: UUID, kind: RingKind = .alarm, sound: AlarmSound, canSnooze: Bool,
        occurrence: Date, hasSystemAlert: Bool = false
    ) {
        self.alarmID = alarmID
        self.kind = kind
        self.sound = sound
        self.canSnooze = canSnooze
        self.occurrence = occurrence
        self.hasSystemAlert = hasSystemAlert
    }
}

public struct Ringing: Hashable, Sendable {
    public var request: RingRequest
    public var outcome: RingOutcome
    /// The iOS alert is still showing and does the vibrating; the app plays nothing itself.
    public var systemAlertActive: Bool
}

public struct RingState: Hashable, Sendable {
    public var ringing: Ringing?
    public var handledOccurrences: [UUID: Date] = [:]

    public init(ringing: Ringing? = nil) {
        self.ringing = ringing
    }

    public var isRinging: Bool { ringing != nil }
}

public enum RingEvent: Hashable, Sendable {
    case alarmDue(RingRequest)
    /// The audio route or the settings changed: re-evaluate the outcome.
    case environmentChanged
    case stopRequested
    case snoozeRequested
    case systemStopped(UUID)
    case systemSnoozed(UUID)
    case autoStopElapsed(UUID)
}

public enum RingEffect: Hashable, Sendable {
    case playTone(Tone, on: AudioOutput)
    case stopTone
    case startVibration
    case stopVibration
    case scheduleAutoStop(UUID)
    case cancelAutoStop
    /// The user (or auto-stop / Do Nothing) ends the occurrence via the system alert.
    case stopSystemAlarm(UUID)
    case snoozeSystemAlarm(UUID)
    /// Remove the iOS alert (and the alarm) so the app can ring itself: while an AlarmKit alarm
    /// is alerting, counting down or paused, iOS keeps the audio (device logs 2026-12-19).
    case releaseSystemAlert(UUID)
    case showRingingNotification(UUID)
    case hideRingingNotification
    /// The occurrence is over (stopped, not snoozed): one-time alarms switch themselves off.
    case alarmFinished(UUID)
    /// Snooze (alarm) or Repeat (timer) was chosen. `needsReschedule`: the system alarm was
    /// already handed off, so the source must schedule the next ring itself.
    case alarmSnoozed(UUID, needsReschedule: Bool)
}

public struct RingEnvironment: Sendable {
    public var route: AudioRoute
    public var settings: AlarmSettings

    public init(route: AudioRoute, settings: AlarmSettings) {
        self.route = route
        self.settings = settings
    }
}

/// Pure state machine for a ringing alarm. All side effects are returned as `RingEffect`s.
public enum RingMachine {
    public static func reduce(
        _ state: inout RingState,
        _ event: RingEvent,
        _ env: RingEnvironment
    ) -> [RingEffect] {
        switch event {
        case .alarmDue(let request): return due(&state, request, env)
        case .environmentChanged: return reevaluate(&state, env)
        case .stopRequested: return finish(&state)
        case .snoozeRequested: return snooze(&state)
        case .systemStopped(let id): return systemStopped(&state, id)
        case .systemSnoozed(let id):
            state.handledOccurrences[id] = nil
            guard isRinging(state, id) else { return [.alarmSnoozed(id, needsReschedule: false)] }
            guard state.ringing?.systemAlertActive == true else { return [] }
            return end(&state) + [.alarmSnoozed(id, needsReschedule: false)]
        case .autoStopElapsed(let id):
            guard isRinging(state, id) else { return [] }
            return finish(&state)
        }
    }

    private static func due(_ state: inout RingState, _ request: RingRequest, _ env: RingEnvironment) -> [RingEffect] {
        let id = request.alarmID
        if isRinging(state, id) { return lateSystemAlert(&state, request) }
        guard !isDuplicate(state, request) else { return [] }
        state.handledOccurrences[id] = request.occurrence

        let effects = finish(&state)
        let outcome = RingOutcomePolicy.outcome(sound: request.sound, route: env.route, settings: env.settings)
        switch outcome {
        case .silent:
            // "Do Nothing": dismiss the system alert at once — it would vibrate otherwise.
            return effects + [.stopSystemAlarm(id), .alarmFinished(id)]
        case .vibrate where request.hasSystemAlert:
            // Keep the genuine iOS alarm screen; it vibrates and offers Stop/Snooze.
            state.ringing = Ringing(request: request, outcome: outcome, systemAlertActive: true)
            return effects + [.scheduleAutoStop(id)]
        case .vibrate, .playTone:
            state.ringing = Ringing(request: request, outcome: outcome, systemAlertActive: false)
            return effects + handOff(request) + transition(from: nil, to: outcome) + [.showRingingNotification(id), .scheduleAutoStop(id)]
        }
    }

    /// AlarmKit reported the alert after the watcher already started ringing: adopt it for
    /// vibration, or dismiss it so it cannot take over the audio.
    private static func lateSystemAlert(_ state: inout RingState, _ request: RingRequest) -> [RingEffect] {
        guard request.hasSystemAlert, var ringing = state.ringing, !ringing.systemAlertActive else { return [] }
        guard ringing.outcome == .vibrate else { return [.releaseSystemAlert(request.alarmID)] }
        ringing.systemAlertActive = true
        ringing.request.hasSystemAlert = true
        state.ringing = ringing
        return [.stopVibration, .hideRingingNotification]
    }

    private static func reevaluate(_ state: inout RingState, _ env: RingEnvironment) -> [RingEffect] {
        guard var ringing = state.ringing else { return [] }
        let outcome = RingOutcomePolicy.outcome(sound: ringing.request.sound, route: env.route, settings: env.settings)
        if ringing.systemAlertActive {
            // Only a tone justifies taking over from the system alert.
            guard case .playTone = outcome else { return [] }
            ringing.systemAlertActive = false
            ringing.outcome = outcome
            state.ringing = ringing
            let id = ringing.request.alarmID
            return [.releaseSystemAlert(id)] + transition(from: nil, to: outcome) + [.showRingingNotification(id)]
        }
        let effects = transition(from: ringing.outcome, to: outcome)
        ringing.outcome = outcome
        state.ringing = ringing
        return effects
    }

    private static func snooze(_ state: inout RingState) -> [RingEffect] {
        guard let ringing = state.ringing, ringing.request.canSnooze else { return [] }
        let id = ringing.request.alarmID
        state.handledOccurrences[id] = nil
        let viaSystem = ringing.systemAlertActive
        return end(&state)
            + (viaSystem ? [.snoozeSystemAlarm(id)] : [])
            + [.alarmSnoozed(id, needsReschedule: !viaSystem)]
    }

    private static func systemStopped(_ state: inout RingState, _ id: UUID) -> [RingEffect] {
        guard isRinging(state, id) else { return [.alarmFinished(id)] }
        // Without an active system alert this is the echo of our own hand-off: keep ringing.
        guard state.ringing?.systemAlertActive == true else { return [] }
        return end(&state) + [.alarmFinished(id)]
    }

    /// Ends the current occurrence for good (Stop, auto-stop, replaced by another alarm).
    private static func finish(_ state: inout RingState) -> [RingEffect] {
        guard let ringing = state.ringing else { return [] }
        let id = ringing.request.alarmID
        return end(&state) + (ringing.systemAlertActive ? [.stopSystemAlarm(id)] : []) + [.alarmFinished(id)]
    }

    private static func end(_ state: inout RingState) -> [RingEffect] {
        guard let ringing = state.ringing else { return [] }
        state.ringing = nil
        guard !ringing.systemAlertActive else { return [.cancelAutoStop] }
        return transition(from: ringing.outcome, to: nil) + [.hideRingingNotification, .cancelAutoStop]
    }

    private static func handOff(_ request: RingRequest) -> [RingEffect] {
        request.hasSystemAlert ? [.releaseSystemAlert(request.alarmID)] : []
    }

    private static func isDuplicate(_ state: RingState, _ request: RingRequest) -> Bool {
        guard let handled = state.handledOccurrences[request.alarmID] else { return false }
        return abs(request.occurrence.timeIntervalSince(handled)) < RingingConstants.duplicateWindow
    }

    private static func isRinging(_ state: RingState, _ id: UUID) -> Bool {
        state.ringing?.request.alarmID == id
    }

    /// Effects to go from one outcome to another; stopping always precedes starting.
    static func transition(from old: RingOutcome?, to new: RingOutcome?) -> [RingEffect] {
        guard old != new else { return [] }
        var effects: [RingEffect] = []
        switch old {
        case .playTone: effects.append(.stopTone)
        case .vibrate: effects.append(.stopVibration)
        case .silent, nil: break
        }
        switch new {
        case .playTone(let tone, let output): effects.append(.playTone(tone, on: output))
        case .vibrate: effects.append(.startVibration)
        case .silent, nil: break
        }
        return effects
    }
}
