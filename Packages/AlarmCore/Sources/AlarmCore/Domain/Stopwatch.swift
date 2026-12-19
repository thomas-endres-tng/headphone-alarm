import Foundation

/// Stopwatch as pure date arithmetic, so it keeps "running" while the app is suspended or killed.
public struct StopwatchState: Codable, Hashable, Sendable {
    /// Set while running.
    public private(set) var startedAt: Date?
    /// Time accumulated before `startedAt`.
    public private(set) var accumulated: TimeInterval = 0
    /// Durations of completed laps, oldest first.
    public private(set) var laps: [TimeInterval] = []

    public init() {}

    public var isRunning: Bool { startedAt != nil }
    public var isIdle: Bool { !isRunning && accumulated == 0 && laps.isEmpty }

    public func elapsed(at now: Date) -> TimeInterval {
        accumulated + (startedAt.map { max(0, now.timeIntervalSince($0)) } ?? 0)
    }

    /// Duration of the lap that is still counting.
    public func currentLap(at now: Date) -> TimeInterval {
        elapsed(at: now) - laps.reduce(0, +)
    }

    public mutating func start(at now: Date) {
        guard !isRunning else { return }
        startedAt = now
    }

    public mutating func stop(at now: Date) {
        guard isRunning else { return }
        accumulated = elapsed(at: now)
        startedAt = nil
    }

    public mutating func lap(at now: Date) {
        guard isRunning else { return }
        laps.append(currentLap(at: now))
    }

    public mutating func reset() {
        guard !isRunning else { return }
        self = StopwatchState()
    }

    /// Indices of the fastest and slowest completed laps; only once two laps are complete.
    public var lapExtremes: (fastest: Int, slowest: Int)? {
        guard laps.count >= 2,
              let fastest = laps.indices.min(by: { laps[$0] < laps[$1] }),
              let slowest = laps.indices.max(by: { laps[$0] < laps[$1] }) else { return nil }
        return (fastest, slowest)
    }
}

/// Formats durations like the Clock app.
public struct ClockDurationFormatter: Sendable {
    private let decimalSeparator: String

    public init(locale: Locale = .autoupdatingCurrent) {
        decimalSeparator = locale.decimalSeparator ?? "."
    }

    /// Stopwatch style: "00:00,00", "1:02:03,45".
    public func stopwatch(_ interval: TimeInterval) -> String {
        let hundredths = Int((max(0, interval) * 100).rounded(.down))
        let (hours, minutes, seconds) = (hundredths / 360_000, hundredths / 6000 % 60, hundredths / 100 % 60)
        let fraction = String(format: "%02d", hundredths % 100)
        let base = hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
            : String(format: "%02d:%02d", minutes, seconds)
        return base + decimalSeparator + fraction
    }

    /// Timer style: "4:59", "1:04:59". Rounds up so a fresh 5-minute timer shows "5:00".
    public func countdown(_ interval: TimeInterval) -> String {
        let total = Int(max(0, interval).rounded(.up))
        let (hours, minutes, seconds) = (total / 3600, total / 60 % 60, total % 60)
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
            : String(format: "%d:%02d", minutes, seconds)
    }

    /// Short description used as default timer label: "5 min", "1 hr, 30 min", "45 sec".
    public func label(_ interval: TimeInterval) -> String {
        let total = Int(max(0, interval).rounded())
        let parts = [(total / 3600, "hr"), (total / 60 % 60, "min"), (total % 60, "sec")]
            .filter { $0.0 > 0 }
            .map { "\($0.0) \($0.1)" }
        return parts.isEmpty ? "0 sec" : parts.joined(separator: ", ")
    }
}
