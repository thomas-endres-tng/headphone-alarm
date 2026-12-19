import Foundation
import Observation

/// Owns the alarm list: persistence, system scheduling and background keep-alive.
@MainActor
@Observable
public final class AlarmStore {
    public private(set) var alarms: [Alarm] = []
    public private(set) var lastError: AlarmSchedulingError?

    @ObservationIgnored private let repository: AlarmRepository
    @ObservationIgnored private let scheduler: AlarmScheduling
    @ObservationIgnored private let keepAlive: KeepAliveCoordinator
    @ObservationIgnored private let nextOccurrence: NextOccurrence
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private var changeHandlers: [@MainActor () -> Void] = []
    /// Last asynchronous follow-up (snooze scheduling); awaited by tests.
    @ObservationIgnored public private(set) var pendingWork: Task<Void, Never>?

    public init(
        repository: AlarmRepository,
        scheduler: AlarmScheduling,
        keepAlive: KeepAliveCoordinator,
        calendar: Calendar,
        now: @escaping @Sendable () -> Date
    ) {
        self.repository = repository
        self.scheduler = scheduler
        self.keepAlive = keepAlive
        self.nextOccurrence = NextOccurrence(calendar: calendar)
        self.now = now
        // A corrupt file must not crash the app; start empty and surface nothing to delete.
        self.alarms = (try? repository.load()) ?? []
    }

    public var authorization: AlarmAuthorization { scheduler.authorization }

    public var isKeepAliveHealthy: Bool { keepAlive.isHealthy }

    public var sortedAlarms: [Alarm] {
        alarms.sorted { ($0.time, $0.id.uuidString) < ($1.time, $1.id.uuidString) }
    }

    public func alarm(withID id: UUID) -> Alarm? {
        alarms.first { $0.id == id }
    }

    /// The alarm an id belongs to — its own id or the id of its pending snooze.
    public func alarm(owning id: UUID) -> Alarm? {
        alarms.first { $0.id == id || $0.pendingSnooze?.id == id }
    }

    public func onChange(_ handler: @escaping @MainActor () -> Void) {
        changeHandlers.append(handler)
    }

    /// Adds or updates an alarm. Saving always switches the alarm on, like the stock app.
    public func save(_ alarm: Alarm) async {
        var alarm = alarm
        alarm.isEnabled = true
        upsert(alarm)
        await schedule(alarm.id)
    }

    public func setEnabled(_ id: UUID, _ isEnabled: Bool) async {
        guard var alarm = alarm(withID: id) else { return }
        alarm.isEnabled = isEnabled
        if !isEnabled { cancelSnooze(of: &alarm) }
        upsert(alarm)
        if isEnabled {
            await schedule(id)
        } else {
            scheduler.cancel(id)
            commit()
        }
    }

    public func delete(_ id: UUID) {
        if var alarm = alarm(withID: id) { cancelSnooze(of: &alarm) }
        alarms.removeAll { $0.id == id }
        scheduler.cancel(id)
        commit()
    }

    /// An occurrence ended with Stop: one-time alarms switch themselves off.
    public func markFinished(_ id: UUID) {
        guard var alarm = alarm(withID: id), !alarm.isRepeating, alarm.isEnabled else { return }
        alarm.isEnabled = false
        alarm.scheduledFireDate = nil
        upsert(alarm)
        scheduler.cancel(id)
        commit()
    }

    /// Snooze after hand-off: a one-off system alarm in `snooze.minutes` (ring-handoff D2).
    public func scheduleSnooze(of id: UUID) async {
        guard var alarm = alarm(withID: id), alarm.isEnabled else { return }
        let snooze = PendingSnooze(fireDate: now().addingTimeInterval(TimeInterval(alarm.snooze.minutes * 60)))
        alarm.pendingSnooze = snooze
        upsert(alarm)
        do {
            try await scheduler.scheduleSnooze(id: snooze.id, for: alarm, at: snooze.fireDate)
            lastError = nil
        } catch {
            lastError = error
        }
        commit()
    }

    private func cancelSnooze(of alarm: inout Alarm) {
        guard let snooze = alarm.pendingSnooze else { return }
        scheduler.cancel(snooze.id)
        alarm.pendingSnooze = nil
        upsert(alarm)
    }

    /// Brings the system's alarms in line with the stored ones (call on launch).
    /// `foreignIDs` are system entries owned by someone else (timers) and are left alone.
    public func reconcileWithSystem(ignoring foreignIDs: Set<UUID> = []) async {
        let system = Set(scheduler.systemAlarms().keys).subtracting(foreignIDs)
        let plan = AlarmReconciler.plan(alarms: alarms, system: system, now: now())
        plan.cancel.forEach(scheduler.cancel)
        for id in plan.clearSnooze {
            guard var alarm = alarm(withID: id) else { continue }
            alarm.pendingSnooze = nil
            upsert(alarm)
        }
        plan.disable.forEach(markFinished)
        for id in plan.schedule { await schedule(id) }
        commit()
    }

    public func requestAuthorizationIfNeeded() async {
        guard scheduler.authorization == .notDetermined else { return }
        _ = await scheduler.requestAuthorization()
    }

    private func schedule(_ id: UUID) async {
        await requestAuthorizationIfNeeded()
        guard var alarm = alarm(withID: id), alarm.isEnabled else { return }
        alarm.scheduledFireDate = alarm.isRepeating ? nil : nextOccurrence.date(for: alarm, after: now())
        upsert(alarm)
        do {
            try await scheduler.schedule(alarm)
            lastError = nil
        } catch {
            lastError = error
        }
        commit()
    }

    private func upsert(_ alarm: Alarm) {
        if let index = alarms.firstIndex(where: { $0.id == alarm.id }) {
            alarms[index] = alarm
        } else {
            alarms.append(alarm)
        }
    }

    private func commit() {
        // Persisting is best effort; the in-memory list stays authoritative for this session.
        try? repository.save(alarms)
        keepAlive.set(.alarms, needed: alarms.contains(where: \.isEnabled))
        changeHandlers.forEach { $0() }
    }
}

extension AlarmStore: RingSource, DueSource {
    public func ringInfo(for id: UUID) -> RingInfo? {
        alarm(owning: id).map {
            RingInfo(kind: .alarm, label: $0.displayLabel, sound: $0.sound, hasSecondaryAction: $0.snooze.isEnabled)
        }
    }

    public func finished(_ id: UUID) {
        guard var alarm = alarm(owning: id) else { return }
        if alarm.pendingSnooze != nil {
            alarm.pendingSnooze = nil
            upsert(alarm)
            commit()
        }
        markFinished(alarm.id)
    }

    public func snoozed(_ id: UUID, needsReschedule: Bool) {
        guard needsReschedule, let owner = alarm(owning: id)?.id else { return }
        pendingWork = Task { await scheduleSnooze(of: owner) }
    }

    public func upcomingDue(after now: Date) -> [(id: UUID, date: Date)] {
        alarms.filter(\.isEnabled).flatMap { alarm -> [(id: UUID, date: Date)] in
            var due = nextOccurrence.date(for: alarm, after: now).map { [(id: alarm.id, date: $0)] } ?? []
            if let snooze = alarm.pendingSnooze, snooze.fireDate > now { due.append((snooze.id, snooze.fireDate)) }
            return due
        }
    }
}

/// Pure launch-time reconciliation between stored alarms and the system's alarms.
public enum AlarmReconciler {
    public struct Plan: Equatable {
        public var schedule: [UUID] = []
        public var disable: [UUID] = []
        public var cancel: [UUID] = []
        /// Alarms whose pending snooze is gone from the system and already past.
        public var clearSnooze: [UUID] = []
    }

    public static func plan(alarms: [Alarm], system: Set<UUID>, now: Date) -> Plan {
        var plan = Plan()
        let enabled = alarms.filter(\.isEnabled)
        let liveSnoozes = enabled.compactMap { alarm -> (alarm: UUID, snooze: UUID)? in
            guard let snooze = alarm.pendingSnooze else { return nil }
            return system.contains(snooze.id) || snooze.fireDate > now ? (alarm.id, snooze.id) : nil
        }
        let owned = Set(enabled.map(\.id)).union(liveSnoozes.map(\.snooze))
        plan.cancel = system.subtracting(owned).sorted { $0.uuidString < $1.uuidString }
        plan.clearSnooze = enabled.filter { $0.pendingSnooze != nil && !liveSnoozes.map(\.alarm).contains($0.id) }.map(\.id)
        for alarm in enabled where !system.contains(alarm.id) {
            let isSnoozed = liveSnoozes.contains { $0.alarm == alarm.id }
            if !alarm.isRepeating, let fireDate = alarm.scheduledFireDate, fireDate <= now {
                if isSnoozed { continue }
                plan.disable.append(alarm.id)
            } else {
                plan.schedule.append(alarm.id)
            }
        }
        return plan
    }
}
