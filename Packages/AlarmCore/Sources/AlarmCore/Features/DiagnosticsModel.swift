import Foundation
import Observation

/// What the app currently "sees" — shown in debug builds to diagnose on-device behaviour.
@MainActor
@Observable
public final class DiagnosticsModel {
    public struct Line: Identifiable, Hashable {
        public let title: String
        public let value: String
        public var id: String { title }
    }

    /// Bumped by `refresh()` so values that are not observable (system alarms) are re-read.
    public private(set) var refreshedAt: Date

    @ObservationIgnored private let routes: RouteMonitor
    @ObservationIgnored private let settings: SettingsStore
    @ObservationIgnored private let alarms: AlarmStore
    @ObservationIgnored private let timers: TimerStore
    @ObservationIgnored private let ring: RingController
    @ObservationIgnored private let scheduler: AlarmScheduling
    @ObservationIgnored private let now: @Sendable () -> Date

    public init(
        routes: RouteMonitor, settings: SettingsStore, alarms: AlarmStore, timers: TimerStore,
        ring: RingController, scheduler: AlarmScheduling, now: @escaping @Sendable () -> Date
    ) {
        self.routes = routes
        self.settings = settings
        self.alarms = alarms
        self.timers = timers
        self.ring = ring
        self.scheduler = scheduler
        self.now = now
        refreshedAt = now()
    }

    public func refresh() {
        routes.refresh()
        refreshedAt = now()
    }

    public var lines: [Line] {
        _ = refreshedAt
        let route = routes.route
        let permitted = settings.settings.permittedOutput(in: route)
        return [
            Line(title: "Route", value: describe(route)),
            Line(title: "Plays on", value: permitted?.displayName ?? "nothing → \(settings.settings.fallback.displayName)"),
            Line(title: "Selection", value: describe(settings.settings.selection)),
            Line(title: "AlarmKit permission", value: "\(scheduler.authorization)"),
            Line(title: "System alarms", value: describe(scheduler.systemAlarms())),
            Line(title: "Enabled alarms", value: "\(alarms.alarms.filter(\.isEnabled).count) of \(alarms.alarms.count)"),
            Line(title: "Active timers", value: "\(timers.timers.count)"),
            Line(title: "Background audio", value: alarms.isKeepAliveHealthy ? "ok" : "FAILED"),
            Line(title: "Ringing", value: ring.state.ringing.map { "\($0.request.kind) → \($0.outcome)" } ?? "no"),
            Line(title: "Last error", value: [alarms.lastError, timers.lastError].compactMap { $0.map { "\($0)" } }.first ?? "none"),
        ]
    }

    private func describe(_ route: AudioRoute) -> String {
        guard !route.outputs.isEmpty else { return "no outputs" }
        return route.outputs.map { "\($0.name) [\($0.kind.rawValue)] \($0.uid)" }.joined(separator: "\n")
    }

    private func describe(_ selection: DeviceSelection) -> String {
        let devices = selection.devices.sorted().joined(separator: ", ")
        return (selection.anyHeadphones ? "Any Headphones" : "—") + (devices.isEmpty ? "" : " + \(devices)")
    }

    private func describe(_ system: [UUID: SystemAlarmState]) -> String {
        guard !system.isEmpty else { return "none" }
        return system.map { "\($0.key.uuidString.prefix(8)): \($0.value)" }.sorted().joined(separator: "\n")
    }
}
