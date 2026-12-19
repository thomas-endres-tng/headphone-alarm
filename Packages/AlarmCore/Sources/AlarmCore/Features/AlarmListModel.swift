import Foundation
import Observation

/// Formats alarm times like the Clock app: "6:45" + "AM" (12 h) or "06:45" (24 h).
public struct AlarmTimeFormatter: Sendable {
    private let locale: Locale
    private let calendar: Calendar

    public init(locale: Locale = .autoupdatingCurrent, calendar: Calendar = .autoupdatingCurrent) {
        self.locale = locale
        self.calendar = calendar
    }

    public var uses12HourClock: Bool {
        (DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: locale) ?? "").contains("a")
    }

    public func parts(_ time: AlarmTime) -> (time: String, period: String?) {
        let hour = uses12HourClock ? (time.hour + 11) % 12 + 1 : time.hour
        let text = uses12HourClock
            ? "\(hour):\(String(format: "%02d", time.minute))"
            : String(format: "%02d:%02d", hour, time.minute)
        guard uses12HourClock else { return (text, nil) }
        let formatter = DateFormatter()
        formatter.locale = locale
        return (text, time.hour < 12 ? formatter.amSymbol : formatter.pmSymbol)
    }
}

@MainActor
@Observable
public final class AlarmListModel {
    public struct Row: Identifiable, Hashable {
        public let id: UUID
        public let time: String
        public let period: String?
        public let subtitle: String
        public let isEnabled: Bool
    }

    @ObservationIgnored private let store: AlarmStore
    @ObservationIgnored private let timers: TimerStore?
    @ObservationIgnored private let summary: RepeatSummary
    @ObservationIgnored private let timeFormatter: AlarmTimeFormatter

    public init(store: AlarmStore, timers: TimerStore? = nil, summary: RepeatSummary, timeFormatter: AlarmTimeFormatter) {
        self.store = store
        self.timers = timers
        self.summary = summary
        self.timeFormatter = timeFormatter
    }

    public var rows: [Row] {
        store.sortedAlarms.map { alarm in
            let parts = timeFormatter.parts(alarm.time)
            return Row(
                id: alarm.id,
                time: parts.time,
                period: parts.period,
                subtitle: summary.subtitle(label: alarm.displayLabel, days: alarm.repeatDays),
                isEnabled: alarm.isEnabled
            )
        }
    }

    public var isEmpty: Bool { store.alarms.isEmpty }

    public var showsPermissionBanner: Bool { store.authorization == .denied }

    public var showsKeepAliveWarning: Bool { !store.isKeepAliveHealthy }

    /// Scheduling failures other than missing permission (which has its own banner).
    public var schedulingErrorMessage: String? {
        let error = [store.lastError, timers?.lastError].compactMap { $0 }.first { $0 != .notAuthorized }
        switch error {
        case .limitReached: return "iOS refused to schedule more alarms and timers (system limit reached)."
        case .failed(let reason): return "iOS could not schedule the alarm: \(reason)"
        case .notAuthorized, nil: return nil
        }
    }

    public func setEnabled(_ id: UUID, _ isEnabled: Bool) async {
        await store.setEnabled(id, isEnabled)
    }

    public func delete(_ ids: [UUID]) {
        ids.forEach(store.delete)
    }

    public func delete(at offsets: IndexSet) {
        let rows = rows
        delete(offsets.map { rows[$0].id })
    }
}
