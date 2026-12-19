import Foundation
import Observation

@MainActor
@Observable
public final class SettingsModel {
    public struct DeviceRow: Identifiable, Hashable {
        public let id: String
        public let name: String
        public let kind: OutputKind
        public let isConnected: Bool
        public let isSelected: Bool
        public let canForget: Bool
    }

    public enum Strings {
        public static let noDevice = "No selected device connected"
        public static let playing = "Playing test sound…"
        public static func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }
    }

    public static let volumePreviewDuration: Duration = .seconds(2)

    public private(set) var testSoundMessage: String?

    @ObservationIgnored private let store: SettingsStore
    @ObservationIgnored private let routes: RouteMonitor
    @ObservationIgnored private let previewer: TonePreviewer

    public init(store: SettingsStore, routes: RouteMonitor, previewer: TonePreviewer) {
        self.store = store
        self.routes = routes
        self.previewer = previewer
    }

    public var alarmVolume: Double { store.settings.alarmVolume }
    public var alarmVolumeText: String { Strings.percent(alarmVolume) }

    public func setAlarmVolume(_ volume: Double) { store.setAlarmVolume(volume) }

    /// Slider released: short preview at the new volume (permitted devices only).
    public func previewVolume() {
        previewer.preview(.tone(.default), duration: Self.volumePreviewDuration)
    }

    public var isAnyHeadphonesSelected: Bool { store.settings.selection.anyHeadphones }

    public var fallback: NoHeadphonesFallback { store.settings.fallback }

    /// "iPhone Speaker" first, then remembered devices, most recently seen first.
    public var devices: [DeviceRow] {
        let connected = Set(routes.route.outputs.map(\.selectionID))
        let remembered = store.settings.knownDevices.sorted { $0.lastSeen > $1.lastSeen }.map(\.output)
        return ([AudioOutput.iPhoneSpeaker] + remembered).map { output in
            DeviceRow(
                id: output.selectionID,
                name: output.displayName,
                kind: output.kind,
                isConnected: connected.contains(output.selectionID),
                isSelected: store.settings.isSelected(output.selectionID),
                canForget: output.kind != .builtInSpeaker
            )
        }
    }

    /// Name of the output that would play an alarm right now, if any.
    public var currentAlarmOutputName: String? {
        RingOutcomePolicy.previewOutput(route: routes.route, settings: store.settings)?.displayName
    }

    /// Re-reads the live route (call when Settings appears).
    public func refresh() { routes.refresh() }

    public func toggleAnyHeadphones() { store.toggleAnyHeadphones() }

    public func toggle(_ id: String) {
        let output = id == AudioOutput.builtInSpeakerID
            ? AudioOutput.iPhoneSpeaker
            : store.settings.knownDevices.first { $0.id == id }?.output
        output.map(store.toggle)
    }

    public func forget(_ id: String) { store.forget(id) }
    public func setFallback(_ fallback: NoHeadphonesFallback) { store.setFallback(fallback) }

    public func playTestSound() {
        switch previewer.preview(.tone(.default), duration: RingingConstants.testSoundDuration) {
        case .played: testSoundMessage = Strings.playing
        case .noPermittedOutput, .nothingToPlay: testSoundMessage = Strings.noDevice
        }
    }
}
