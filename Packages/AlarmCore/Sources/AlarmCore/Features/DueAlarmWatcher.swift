import Foundation

/// Safety net in case AlarmKit state updates are not delivered to the backgrounded app:
/// sleeps until the next alarm or timer is due and reports it (see design.md D2).
@MainActor
public final class DueAlarmWatcher {
    /// Ignore wake-ups that arrive much later than planned (e.g. after the app was suspended).
    public static let maximumLateness: TimeInterval = 60

    private let sources: [DueSource]
    private let sleeper: Sleeper
    private let now: @Sendable () -> Date
    private let onDue: @MainActor (UUID, Date) -> Void
    private var task: Task<Void, Never>?

    public init(
        sources: [DueSource],
        sleeper: @escaping Sleeper,
        now: @escaping @Sendable () -> Date,
        onDue: @escaping @MainActor (UUID, Date) -> Void
    ) {
        self.sources = sources
        self.sleeper = sleeper
        self.now = now
        self.onDue = onDue
    }

    public func start() {
        sources.forEach { $0.onChange { [weak self] in self?.reschedule() } }
        reschedule()
    }

    public func reschedule() {
        task?.cancel()
        let start = now()
        guard let next = Self.nextDue(sources.flatMap { $0.upcomingDue(after: start) }) else { return }
        let delay = max(0, next.date.timeIntervalSince(start))
        let sleeper = sleeper
        task = Task { [weak self] in
            do { try await sleeper(.milliseconds(Int64(delay * 1000))) } catch { return }
            self?.fire(next)
        }
    }

    private func fire(_ next: (ids: [UUID], date: Date)) {
        if now().timeIntervalSince(next.date) <= Self.maximumLateness {
            next.ids.forEach { onDue($0, next.date) }
        }
        reschedule()
    }

    /// The earliest due date and every id due at exactly that instant.
    public static func nextDue(_ upcoming: [(id: UUID, date: Date)]) -> (ids: [UUID], date: Date)? {
        guard let earliest = upcoming.map(\.date).min() else { return nil }
        return (upcoming.filter { $0.date == earliest }.map(\.id), earliest)
    }
}
