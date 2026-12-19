import Foundation
import Observation

/// Owns active and recent countdown timers: persistence, system scheduling, keep-alive.
@MainActor
@Observable
public final class TimerStore {
    public enum Keys {
        public static let timers = "timers.active"
        public static let recents = "timers.recents"
    }

    public private(set) var timers: [CountdownTimer]
    public private(set) var recents: [RecentTimer]
    public private(set) var lastError: AlarmSchedulingError?

    @ObservationIgnored private let storage: KeyValueStoring
    @ObservationIgnored private let scheduler: TimerScheduling
    @ObservationIgnored private let keepAlive: KeepAliveCoordinator
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private var changeHandlers: [@MainActor () -> Void] = []
    /// Last asynchronous follow-up (rescheduling after Repeat); awaited by tests.
    @ObservationIgnored public private(set) var pendingWork: Task<Void, Never>?

    public init(
        storage: KeyValueStoring,
        scheduler: TimerScheduling,
        keepAlive: KeepAliveCoordinator,
        now: @escaping @Sendable () -> Date
    ) {
        self.storage = storage
        self.scheduler = scheduler
        self.keepAlive = keepAlive
        self.now = now
        timers = storage.value([CountdownTimer].self, forKey: Keys.timers) ?? []
        recents = storage.value([RecentTimer].self, forKey: Keys.recents) ?? []
    }

    public var ids: Set<UUID> { Set(timers.map(\.id)) }

    /// The most recently started active timer (target of the grey "Cancel" button).
    public var latestTimer: CountdownTimer? { timers.last }

    public func timer(withID id: UUID) -> CountdownTimer? {
        timers.first { $0.id == id }
    }

    /// Active timers, soonest to finish first.
    public func sortedTimers(at date: Date) -> [CountdownTimer] {
        timers.sorted { ($0.remaining(at: date), $0.id.uuidString) < ($1.remaining(at: date), $1.id.uuidString) }
    }

    public func start(duration: TimeInterval, label: String, sound: AlarmSound) async {
        guard duration > 0 else { return }
        let label = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let timer = CountdownTimer(
            duration: duration, label: label, sound: sound,
            state: .running(endDate: now().addingTimeInterval(duration))
        )
        timers.append(timer)
        recents = RecentTimer.inserting(RecentTimer(duration: duration, label: label, sound: sound), into: recents)
        do {
            try await scheduler.scheduleTimer(timer, remaining: duration)
            lastError = nil
        } catch {
            lastError = error
        }
        commit()
    }

    public func start(recent id: UUID) async {
        guard let recent = recents.first(where: { $0.id == id }) else { return }
        await start(duration: recent.duration, label: recent.label, sound: recent.sound)
    }

    public func pause(_ id: UUID) {
        update(id) { $0.pause(at: now()) }
        scheduler.pauseTimer(id)
    }

    public func resume(_ id: UUID) {
        update(id) { $0.resume(at: now()) }
        scheduler.resumeTimer(id)
    }

    public func cancel(_ id: UUID) {
        timers.removeAll { $0.id == id }
        scheduler.cancelTimer(id)
        commit()
    }

    public func deleteRecent(_ id: UUID) {
        recents.removeAll { $0.id == id }
        commit()
    }

    /// Drops running timers that finished while the app was not running (call on launch).
    public func reconcile(systemIDs: Set<UUID>) {
        let date = now()
        timers.removeAll { timer in
            if case .running(let endDate) = timer.state { return endDate <= date && !systemIDs.contains(timer.id) }
            return false
        }
        commit()
    }

    public func onChange(_ handler: @escaping @MainActor () -> Void) {
        changeHandlers.append(handler)
    }

    private func update(_ id: UUID, _ change: (inout CountdownTimer) -> Void) {
        guard let index = timers.firstIndex(where: { $0.id == id }) else { return }
        change(&timers[index])
        commit()
    }

    private func commit() {
        storage.setValue(timers, forKey: Keys.timers)
        storage.setValue(recents, forKey: Keys.recents)
        keepAlive.set(.timers, needed: timers.contains(where: \.isRunning))
        changeHandlers.forEach { $0() }
    }
}

extension CountdownTimer {
    /// The label shown to the user; defaults to the duration ("5 min") like the stock app.
    public var displayLabel: String {
        label.isEmpty ? ClockDurationFormatter().label(duration) : label
    }
}

extension TimerStore: RingSource, DueSource {
    public func ringInfo(for id: UUID) -> RingInfo? {
        timer(withID: id).map {
            RingInfo(kind: .timer, label: $0.displayLabel, sound: $0.sound, hasSecondaryAction: true)
        }
    }

    public func finished(_ id: UUID) {
        guard timer(withID: id) != nil else { return }
        timers.removeAll { $0.id == id }
        scheduler.cancelTimer(id)
        commit()
    }

    /// "Repeat": restart locally. Via the system alert AlarmKit restarts its own countdown;
    /// after a hand-off the system timer is gone and must be scheduled again.
    public func snoozed(_ id: UUID, needsReschedule: Bool) {
        update(id) { $0.restart(at: now()) }
        guard needsReschedule, let timer = timer(withID: id) else { return }
        pendingWork = Task {
            do throws(AlarmSchedulingError) {
                try await scheduler.scheduleTimer(timer, remaining: timer.duration)
                lastError = nil
            } catch {
                lastError = error
            }
        }
    }

    public func upcomingDue(after date: Date) -> [(id: UUID, date: Date)] {
        timers.compactMap { timer in
            guard case .running(let endDate) = timer.state, endDate > date else { return nil }
            return (timer.id, endDate)
        }
    }
}
