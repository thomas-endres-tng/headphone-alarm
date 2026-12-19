import Foundation
import Observation

/// Aggregates everything that needs the background audio session (enabled alarms, running
/// timers) and drives the single keep-alive port.
@MainActor
@Observable
public final class KeepAliveCoordinator {
    public enum Demand: String, Sendable { case alarms, timers }

    public private(set) var isHealthy = true

    @ObservationIgnored private let keepAlive: KeepAliveControlling
    @ObservationIgnored private var demands: Set<Demand> = []

    public init(keepAlive: KeepAliveControlling) {
        self.keepAlive = keepAlive
    }

    public func set(_ demand: Demand, needed: Bool) {
        if needed { demands.insert(demand) } else { demands.remove(demand) }
        let active = !demands.isEmpty
        isHealthy = keepAlive.setActive(active) || !active
    }
}
