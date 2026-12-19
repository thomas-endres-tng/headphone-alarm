import Foundation
import Observation

@MainActor
@Observable
public final class AlarmEditorModel {
    public enum Mode: Equatable { case add, edit }

    public let mode: Mode
    public var time: AlarmTime
    public var repeatDays: Set<Weekday>
    public var label: String
    public var sound: AlarmSound
    public var snooze: SnoozeSetting

    @ObservationIgnored private let id: UUID
    @ObservationIgnored private let store: AlarmStore
    @ObservationIgnored private let summary: RepeatSummary
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let previewer: TonePreviewer

    public init(
        alarm: Alarm?,
        defaultTime: AlarmTime,
        store: AlarmStore,
        summary: RepeatSummary,
        calendar: Calendar,
        previewer: TonePreviewer
    ) {
        let draft = alarm ?? Alarm(time: defaultTime)
        self.mode = alarm == nil ? .add : .edit
        self.id = draft.id
        self.time = draft.time
        self.repeatDays = draft.repeatDays
        // The default label is shown as placeholder, not as editable text (stock behaviour).
        self.label = draft.label == Alarm.Defaults.label ? "" : draft.label
        self.sound = draft.sound
        self.snooze = draft.snooze
        self.store = store
        self.summary = summary
        self.calendar = calendar
        self.previewer = previewer
    }

    public var title: String { mode == .add ? "Add Alarm" : "Edit Alarm" }
    public var repeatText: String { summary.text(for: repeatDays) }
    public var orderedWeekdays: [Weekday] { Weekday.ordered(for: calendar) }

    public func pickerTitle(for day: Weekday) -> String { summary.pickerTitle(for: day) }

    /// Bridges the wheel picker's `Date` binding to `AlarmTime`.
    public var timeAsDate: Date {
        get {
            calendar.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: time.hour, minute: time.minute))
                ?? Date(timeIntervalSinceReferenceDate: 0)
        }
        set { time = AlarmTime(date: newValue, calendar: calendar) }
    }

    public func toggle(_ day: Weekday) {
        if repeatDays.contains(day) { repeatDays.remove(day) } else { repeatDays.insert(day) }
    }

    public func select(_ sound: AlarmSound) {
        self.sound = sound
        previewer.preview(sound)
    }

    public func stopPreview() { previewer.stop() }

    public func save() async {
        stopPreview()
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let alarm = Alarm(
            id: id,
            time: time,
            repeatDays: repeatDays,
            label: trimmed.isEmpty ? Alarm.Defaults.label : trimmed,
            sound: sound,
            snooze: SnoozeSetting(isEnabled: snooze.isEnabled, minutes: snooze.minutes)
        )
        await store.save(alarm)
    }

    public func delete() {
        stopPreview()
        store.delete(id)
    }
}

/// Previews tones — only ever through permitted headphones.
@MainActor
public final class TonePreviewer {
    public enum Result: Equatable { case played, noPermittedOutput, nothingToPlay }

    private let routes: RouteMonitor
    private let settings: SettingsStore
    private let player: TonePlaying
    private let deviceVolume: DeviceVolumeReading

    public init(routes: RouteMonitor, settings: SettingsStore, player: TonePlaying, deviceVolume: DeviceVolumeReading) {
        self.routes = routes
        self.settings = settings
        self.player = player
        self.deviceVolume = deviceVolume
    }

    @discardableResult
    public func preview(_ sound: AlarmSound, duration: Duration? = nil) -> Result {
        player.stop()
        routes.refresh()
        guard case .tone(let tone) = sound else { return .nothingToPlay }
        guard let output = RingOutcomePolicy.previewOutput(route: routes.route, settings: settings.settings) else {
            return .noPermittedOutput
        }
        // Previews never change the device volume; they only boost (alarm-volume design D1).
        let gain = AlarmVolume.boostGain(target: settings.settings.alarmVolume, deviceVolume: deviceVolume.outputVolume)
        player.play(tone, on: output, loop: false, duration: duration, volume: gain)
        return .played
    }

    public func stop() { player.stop() }
}
