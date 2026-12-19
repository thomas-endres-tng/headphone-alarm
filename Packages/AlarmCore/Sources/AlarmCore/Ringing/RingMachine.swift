import Foundation

public enum RingingConstants {
    /// The stock alarm stops ringing on its own after 15 minutes.
    public static let autoStopAfter: Duration = .seconds(15 * 60)
    public static let vibrationInterval: Duration = .seconds(2)
    public static let testSoundDuration: Duration = .seconds(3)
    /// A due event this close to an already handled one is a duplicate (AlarmKit + watcher).
    public static let duplicateWindow: TimeInterval = 60
}

/// What is needed to ring a specific alarm occurrence.
public struct RingRequest: Hashable, Sendable {
    public var alarmID: UUID
    public var kind: RingKind
    public var sound: AlarmSound
    public var canSnooze: Bool
    /// When the occurrence became due; deduplicates AlarmKit and the safety-net watcher.
    public var occurrence: Date

    public init(alarmID: UUID, kind: RingKind = .alarm, sound: AlarmSound, canSnooze: Bool, occurrence: Date) {
        self.alarmID = alarmID
        self.kind = kind
        self.sound = sound
        self.canSnooze = canSnooze
        self.occurrence = occurrence
    }
}

public struct Ringing: Hashable, Sendable {
    public var request: RingRequest
    public var outcome: RingOutcome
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
    case stopSystemAlarm(UUID)
    case snoozeSystemAlarm(UUID)
    /// The occurrence is over (stopped, not snoozed): one-time alarms switch themselves off.
    case alarmFinished(UUID)
    /// Snooze (alarm) or Repeat (timer) was chosen.
    case alarmSnoozed(UUID)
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
        case .stopRequested:
            guard let id = state.ringing?.request.alarmID else { return [] }
            return end(&state) + [.stopSystemAlarm(id), .alarmFinished(id)]
        case .snoozeRequested:
            guard let ringing = state.ringing, ringing.request.canSnooze else { return [] }
            let id = ringing.request.alarmID
            state.handledOccurrences[id] = nil
            return end(&state) + [.snoozeSystemAlarm(id), .alarmSnoozed(id)]
        case .systemStopped(let id):
            return (isRinging(state, id) ? end(&state) : []) + [.alarmFinished(id)]
        case .systemSnoozed(let id):
            state.handledOccurrences[id] = nil
            return (isRinging(state, id) ? end(&state) : []) + [.alarmSnoozed(id)]
        case .autoStopElapsed(let id):
            guard isRinging(state, id) else { return [] }
            return end(&state) + [.stopSystemAlarm(id), .alarmFinished(id)]
        }
    }

    private static func due(_ state: inout RingState, _ request: RingRequest, _ env: RingEnvironment) -> [RingEffect] {
        let id = request.alarmID
        guard !isRinging(state, id), !isDuplicate(state, request) else { return [] }
        state.handledOccurrences[id] = request.occurrence

        var effects: [RingEffect] = []
        if let previous = state.ringing?.request.alarmID {
            effects += end(&state) + [.stopSystemAlarm(previous), .alarmFinished(previous)]
        }
        let outcome = RingOutcomePolicy.outcome(sound: request.sound, route: env.route, settings: env.settings)
        if outcome == .silent {
            // "Do nothing": dismiss the (silent) system alert right away.
            return effects + [.stopSystemAlarm(id), .alarmFinished(id)]
        }
        state.ringing = Ringing(request: request, outcome: outcome)
        return effects + transition(from: nil, to: outcome) + [.scheduleAutoStop(id)]
    }

    private static func reevaluate(_ state: inout RingState, _ env: RingEnvironment) -> [RingEffect] {
        guard var ringing = state.ringing else { return [] }
        let outcome = RingOutcomePolicy.outcome(sound: ringing.request.sound, route: env.route, settings: env.settings)
        let effects = transition(from: ringing.outcome, to: outcome)
        ringing.outcome = outcome
        state.ringing = ringing
        return effects
    }

    private static func end(_ state: inout RingState) -> [RingEffect] {
        let outcome = state.ringing?.outcome
        state.ringing = nil
        return transition(from: outcome, to: nil) + [.cancelAutoStop]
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
