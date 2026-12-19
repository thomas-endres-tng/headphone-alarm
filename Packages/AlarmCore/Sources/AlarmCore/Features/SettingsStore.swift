import Foundation
import Observation

@MainActor
@Observable
public final class SettingsStore {
    public private(set) var settings: AlarmSettings

    @ObservationIgnored private let repository: SettingsRepository
    @ObservationIgnored private var changeHandlers: [@MainActor () -> Void] = []

    public init(repository: SettingsRepository) {
        self.repository = repository
        self.settings = repository.load()
    }

    public func onChange(_ handler: @escaping @MainActor () -> Void) {
        changeHandlers.append(handler)
    }

    public func toggleAnyHeadphones() { update { $0.toggleAnyHeadphones() } }
    public func toggle(_ output: AudioOutput) { update { $0.toggle(output) } }
    public func forget(_ selectionID: String) { update { $0.forget(selectionID) } }
    public func setFallback(_ fallback: NoHeadphonesFallback) { update { $0.fallback = fallback } }

    public func remember(_ route: AudioRoute, at date: Date) {
        var copy = settings
        guard copy.remember(route, at: date) else { return }
        settings = copy
        repository.save(settings)
    }

    private func update(_ change: (inout AlarmSettings) -> Void) {
        change(&settings)
        repository.save(settings)
        changeHandlers.forEach { $0() }
    }
}

/// Observable mirror of the current audio route; the only subscriber of `AudioRouteProviding`.
@MainActor
@Observable
public final class RouteMonitor {
    public private(set) var route: AudioRoute
    @ObservationIgnored private var handlers: [@MainActor (AudioRoute) -> Void] = []

    public init(provider: AudioRouteProviding) {
        route = provider.currentRoute
        provider.observe { [weak self] route in
            guard let self else { return }
            self.route = route
            self.handlers.forEach { $0(route) }
        }
    }

    public func onChange(_ handler: @escaping @MainActor (AudioRoute) -> Void) {
        handlers.append(handler)
    }
}
