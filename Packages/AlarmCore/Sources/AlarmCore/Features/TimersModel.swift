import Foundation
import Observation

@MainActor
@Observable
public final class TimersModel {
    public struct ActiveRow: Identifiable, Hashable {
        public let id: UUID
        public let remaining: String
        public let label: String
        public let progress: Double
        public let isRunning: Bool
    }

    public struct RecentRow: Identifiable, Hashable {
        public let id: UUID
        public let duration: String
        public let label: String
    }

    public var duration = TimerDuration.default
    public var label = ""
    public private(set) var sound: AlarmSound = .tone(.default)

    @ObservationIgnored private let store: TimerStore
    @ObservationIgnored private let previewer: TonePreviewer
    @ObservationIgnored private let formatter: ClockDurationFormatter

    public init(store: TimerStore, previewer: TonePreviewer, formatter: ClockDurationFormatter = ClockDurationFormatter()) {
        self.store = store
        self.previewer = previewer
        self.formatter = formatter
    }

    public var canStart: Bool { !duration.isZero }

    public func activeRows(at date: Date) -> [ActiveRow] {
        store.sortedTimers(at: date).map {
            ActiveRow(
                id: $0.id,
                remaining: formatter.countdown($0.remaining(at: date)),
                label: $0.displayLabel,
                progress: $0.progress(at: date),
                isRunning: $0.isRunning
            )
        }
    }

    public var recentRows: [RecentRow] {
        store.recents.map {
            RecentRow(
                id: $0.id,
                duration: formatter.countdown($0.duration),
                label: $0.label.isEmpty ? formatter.label($0.duration) : $0.label
            )
        }
    }

    public var hasActiveTimers: Bool { !store.timers.isEmpty }

    public func start() async {
        guard canStart else { return }
        previewer.stop()
        await store.start(duration: duration.interval, label: label, sound: sound)
    }

    /// The grey "Cancel" button cancels the most recently started timer, like the stock app.
    public var canCancel: Bool { store.latestTimer != nil }

    public func cancelLatest() {
        store.latestTimer.map { store.cancel($0.id) }
    }

    public func select(_ sound: AlarmSound) {
        self.sound = sound
        previewer.preview(sound)
    }

    public func stopPreview() { previewer.stop() }

    public func togglePause(_ id: UUID) {
        guard let timer = store.timer(withID: id) else { return }
        if timer.isRunning { store.pause(id) } else { store.resume(id) }
    }

    public func cancel(_ id: UUID) { store.cancel(id) }
    public func startRecent(_ id: UUID) async { await store.start(recent: id) }
    public func deleteRecent(_ id: UUID) { store.deleteRecent(id) }
}
