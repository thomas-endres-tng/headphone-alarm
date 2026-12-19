import Foundation
import Observation

public enum AppTab: String, CaseIterable, Codable, Sendable {
    case alarms, stopwatch, timers

    public var title: String {
        switch self {
        case .alarms: "Alarms"
        case .stopwatch: "Stopwatch"
        case .timers: "Timers"
        }
    }

    public var systemImage: String {
        switch self {
        case .alarms: "alarm.fill"
        case .stopwatch: "stopwatch.fill"
        case .timers: "timer"
        }
    }
}

/// Selected tab of the start screen, restored on launch like the stock Clock app.
@MainActor
@Observable
public final class NavigationModel {
    public static let storageKey = "navigation.selectedTab"

    public var selectedTab: AppTab {
        didSet { storage.setValue(selectedTab, forKey: Self.storageKey) }
    }

    @ObservationIgnored private let storage: KeyValueStoring

    public init(storage: KeyValueStoring) {
        self.storage = storage
        selectedTab = storage.value(AppTab.self, forKey: Self.storageKey) ?? .alarms
    }
}
