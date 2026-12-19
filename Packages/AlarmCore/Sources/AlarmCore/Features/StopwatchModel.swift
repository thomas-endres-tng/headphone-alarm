import Foundation
import Observation

@MainActor
@Observable
public final class StopwatchModel {
    public enum LapHighlight: Hashable { case none, fastest, slowest }

    public struct LapRow: Identifiable, Hashable {
        public let id: Int
        public let title: String
        public let time: String
        public let highlight: LapHighlight
    }

    public static let storageKey = "stopwatch"

    public private(set) var state: StopwatchState

    @ObservationIgnored private let storage: KeyValueStoring
    @ObservationIgnored private let formatter: ClockDurationFormatter
    @ObservationIgnored private let now: @Sendable () -> Date

    public init(storage: KeyValueStoring, formatter: ClockDurationFormatter = ClockDurationFormatter(), now: @escaping @Sendable () -> Date) {
        self.storage = storage
        self.formatter = formatter
        self.now = now
        state = storage.value(StopwatchState.self, forKey: Self.storageKey) ?? StopwatchState()
    }

    public var isRunning: Bool { state.isRunning }
    public var primaryTitle: String { isRunning ? "Stop" : "Start" }
    public var secondaryTitle: String { isRunning || state.isIdle ? "Lap" : "Reset" }
    public var isSecondaryEnabled: Bool { !state.isIdle }

    /// Right button: Start / Stop.
    public func primaryTapped() {
        let (running, date) = (isRunning, now())
        mutate { running ? $0.stop(at: date) : $0.start(at: date) }
    }

    /// Left button: Lap / Reset.
    public func secondaryTapped() {
        let (running, date) = (isRunning, now())
        mutate { running ? $0.lap(at: date) : $0.reset() }
    }

    public func elapsed(at date: Date) -> TimeInterval { state.elapsed(at: date) }

    public func elapsedText(at date: Date) -> String { formatter.stopwatch(state.elapsed(at: date)) }

    /// Newest first; the counting lap is on top while the stopwatch has been started.
    public func lapRows(at date: Date) -> [LapRow] {
        let extremes = state.lapExtremes
        var rows = state.laps.enumerated().map { index, duration in
            LapRow(
                id: index + 1,
                title: "Lap \(index + 1)",
                time: formatter.stopwatch(duration),
                highlight: index == extremes?.fastest ? .fastest : index == extremes?.slowest ? .slowest : .none
            )
        }
        if !state.isIdle {
            let number = state.laps.count + 1
            rows.append(LapRow(id: number, title: "Lap \(number)", time: formatter.stopwatch(state.currentLap(at: date)), highlight: .none))
        }
        return rows.reversed()
    }

    private func mutate(_ change: (inout StopwatchState) -> Void) {
        change(&state)
        storage.setValue(state, forKey: Self.storageKey)
    }
}
