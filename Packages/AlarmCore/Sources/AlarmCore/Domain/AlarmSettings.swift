import Foundation

/// Which outputs may play alarms and timers.
public struct DeviceSelection: Codable, Hashable, Sendable {
    /// Every headphone-kind output is permitted.
    public var anyHeadphones: Bool
    /// Explicitly ticked devices (`AudioOutput.selectionID`), of any kind.
    public var devices: Set<String>

    public init(anyHeadphones: Bool = true, devices: Set<String> = []) {
        self.anyHeadphones = anyHeadphones
        self.devices = devices
    }

    public static let anyHeadphones = DeviceSelection()
}

public enum NoHeadphonesFallback: String, Codable, CaseIterable, Sendable {
    case vibrateOnly
    case doNothing

    public var displayName: String {
        switch self {
        case .vibrateOnly: "Vibrate Only"
        case .doNothing: "Do Nothing"
        }
    }
}

public struct KnownDevice: Identifiable, Codable, Hashable, Sendable {
    public var output: AudioOutput
    public var lastSeen: Date

    public var id: String { output.selectionID }

    public init(output: AudioOutput, lastSeen: Date) {
        self.output = output
        self.lastSeen = lastSeen
    }
}

public struct AlarmSettings: Hashable, Sendable {
    public var selection: DeviceSelection
    public var fallback: NoHeadphonesFallback
    public var knownDevices: [KnownDevice]
    /// Fraction of full volume for alarms and timers (`AlarmVolume.range`).
    public private(set) var alarmVolume: Double

    public init(
        selection: DeviceSelection = .anyHeadphones,
        fallback: NoHeadphonesFallback = .vibrateOnly,
        knownDevices: [KnownDevice] = [],
        alarmVolume: Double = AlarmVolume.default
    ) {
        self.selection = selection
        self.fallback = fallback
        self.knownDevices = knownDevices
        self.alarmVolume = AlarmVolume.clamped(alarmVolume)
    }

    public mutating func setAlarmVolume(_ volume: Double) {
        alarmVolume = AlarmVolume.clamped(volume)
    }

    public func isPermitted(_ output: AudioOutput) -> Bool {
        (selection.anyHeadphones && output.isHeadphone) || selection.devices.contains(output.selectionID)
    }

    /// The output that may play right now, or `nil`: a single active output that is permitted,
    /// or — for multi-output routes — a permitted one if every output is a headphone.
    public func permittedOutput(in route: AudioRoute) -> AudioOutput? {
        if route.outputs.count == 1, let output = route.outputs.first {
            return isPermitted(output) ? output : nil
        }
        guard route.isHeadphonesOnly else { return nil }
        return route.outputs.first(where: isPermitted)
    }

    public func isSelected(_ selectionID: String) -> Bool {
        selection.devices.contains(selectionID)
    }

    /// Ticking "Any Headphones" removes specific headphones (they are covered) but keeps other
    /// devices; unticking it is only possible while something else stays ticked.
    public mutating func toggleAnyHeadphones() {
        if selection.anyHeadphones {
            guard !selection.devices.isEmpty else { return }
            selection.anyHeadphones = false
        } else {
            selection.anyHeadphones = true
            selection.devices = selection.devices.filter { !isHeadphone(selectionID: $0) }
        }
    }

    /// Ticking a specific headphone switches "Any Headphones" off; an empty selection falls back
    /// to "Any Headphones" (never a list that silently permits nothing).
    public mutating func toggle(_ output: AudioOutput) {
        let id = output.selectionID
        if selection.devices.contains(id) {
            selection.devices.remove(id)
        } else {
            selection.devices.insert(id)
            if output.isHeadphone { selection.anyHeadphones = false }
        }
        if !selection.anyHeadphones && selection.devices.isEmpty { selection.anyHeadphones = true }
    }

    public mutating func forget(_ selectionID: String) {
        guard selectionID != AudioOutput.builtInSpeakerID else { return }
        knownDevices.removeAll { $0.id == selectionID }
        selection.devices.remove(selectionID)
        if !selection.anyHeadphones && selection.devices.isEmpty { selection.anyHeadphones = true }
    }

    /// Remembers every output on the route except the built-in speaker/receiver (the iPhone
    /// Speaker row is always shown); returns whether anything changed.
    @discardableResult
    public mutating func remember(_ route: AudioRoute, at date: Date) -> Bool {
        var changed = false
        for output in route.outputs where output.kind != .builtInSpeaker && output.kind != .builtInReceiver {
            if let index = knownDevices.firstIndex(where: { $0.id == output.selectionID }) {
                knownDevices[index].output = output
                knownDevices[index].lastSeen = date
            } else {
                knownDevices.append(KnownDevice(output: output, lastSeen: date))
            }
            changed = true
        }
        return changed
    }

    private func isHeadphone(selectionID: String) -> Bool {
        knownDevices.first { $0.id == selectionID }?.output.isHeadphone ?? false
    }
}

// MARK: - Persistence with migration from earlier versions (design.md D4)

extension AlarmSettings: Codable {
    private enum CodingKeys: String, CodingKey {
        case selection, fallback, knownDevices, alarmVolume
        case knownHeadphones // legacy
    }

    /// Legacy `HeadphoneSelection` enum as synthesised by Swift: {"any":{}} / {"specific":{"_0":[…]}}.
    private enum LegacySelection: Decodable {
        case any
        case specific(Set<String>)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawFallback = try container.decodeIfPresent(String.self, forKey: .fallback)
        fallback = rawFallback.flatMap(NoHeadphonesFallback.init(rawValue:)) ?? .vibrateOnly
        knownDevices = try container.decodeIfPresent([KnownDevice].self, forKey: .knownDevices)
            ?? container.decodeIfPresent([KnownDevice].self, forKey: .knownHeadphones)
            ?? []
        if let current = try? container.decode(DeviceSelection.self, forKey: .selection) {
            selection = current
        } else {
            switch try container.decodeIfPresent(LegacySelection.self, forKey: .selection) {
            case .specific(let uids): selection = DeviceSelection(anyHeadphones: false, devices: uids)
            case .any, nil: selection = .anyHeadphones
            }
        }
        if rawFallback == "playOnSpeaker" {
            selection.devices.insert(AudioOutput.builtInSpeakerID)
        }
        alarmVolume = AlarmVolume.clamped(try container.decodeIfPresent(Double.self, forKey: .alarmVolume) ?? AlarmVolume.default)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(selection, forKey: .selection)
        try container.encode(fallback, forKey: .fallback)
        try container.encode(knownDevices, forKey: .knownDevices)
        try container.encode(alarmVolume, forKey: .alarmVolume)
    }
}
