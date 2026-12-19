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
        upsert(alarm)
        if isEnabled {
            await schedule(id)
        } else {
            scheduler.cancel(id)
            commit()
        }
    }

    public func delete(_ id: UUID) {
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

    /// Brings the system's alarms in line with the stored ones (call on launch).
    /// `foreignIDs` are system entries owned by someone else (timers) and are left alone.
    public func reconcileWithSystem(ignoring foreignIDs: Set<UUID> = []) async {
        let system = Set(scheduler.systemAlarms().keys).subtracting(foreignIDs)
        let plan = AlarmReconciler.plan(alarms: alarms, system: system, now: now())
        plan.cancel.forEach(scheduler.cancel)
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
        alarm(withID: id).map {
            RingInfo(kind: .alarm, label: $0.displayLabel, sound: $0.sound, hasSecondaryAction: $0.snooze.isEnabled)
        }
    }

    public func finished(_ id: UUID) { markFinished(id) }

    public func snoozed(_ id: UUID) {}

    public func upcomingDue(after now: Date) -> [(id: UUID, date: Date)] {
        alarms.filter(\.isEnabled).compactMap { alarm in
            nextOccurrence.date(for: alarm, after: now).map { (alarm.id, $0) }
        }
    }
}

/// Pure launch-time reconciliation between stored alarms and the system's alarms.
public enum AlarmReconciler {
    public struct Plan: Equatable {
        public var schedule: [UUID] = []
        public var disable: [UUID] = []
        public var cancel: [UUID] = []
    }

    public static func plan(alarms: [Alarm], system: Set<UUID>, now: Date) -> Plan {
        var plan = Plan()
        let enabledIDs = Set(alarms.filter(\.isEnabled).map(\.id))
        plan.cancel = system.subtracting(enabledIDs).sorted { $0.uuidString < $1.uuidString }
        for alarm in alarms where alarm.isEnabled && !system.contains(alarm.id) {
            if !alarm.isRepeating, let fireDate = alarm.scheduledFireDate, fireDate <= now {
                plan.disable.append(alarm.id)
            } else {
                plan.schedule.append(alarm.id)
            }
        }
        return plan
    }
}
