import Foundation

public enum OutputKind: String, Codable, CaseIterable, Sendable {
    case wiredHeadphones, bluetoothA2DP, bluetoothLE, bluetoothHFP, usbAudio
    case builtInSpeaker, builtInReceiver, airPlay, carPlay, hdmi, lineOut, other

    /// Only these kinds may ever carry alarm audio. Everything else is a loudspeaker
    /// (or unknown) and is treated as unsafe.
    public var isHeadphone: Bool {
        switch self {
        case .wiredHeadphones, .bluetoothA2DP, .bluetoothLE, .bluetoothHFP, .usbAudio: true
        case .builtInSpeaker, .builtInReceiver, .airPlay, .carPlay, .hdmi, .lineOut, .other: false
        }
    }
}

public struct AudioOutput: Identifiable, Codable, Hashable, Sendable {
    /// Stable identifier of the port (`AVAudioSessionPortDescription.uid`).
    public let uid: String
    public var name: String
    public var kind: OutputKind

    public var id: String { uid }
    public var isHeadphone: Bool { kind.isHeadphone }
    /// Name for the UI; iOS calls the built-in speaker just "Speaker".
    public var displayName: String { kind == .builtInSpeaker ? "iPhone Speaker" : name }

    /// Identity used in the device selection. The built-in speaker is matched by kind because its
    /// port UID is not documented as stable.
    public var selectionID: String { kind == .builtInSpeaker ? Self.builtInSpeakerID : uid }

    public static let builtInSpeakerID = "builtInSpeaker"
    /// The always-present "iPhone Speaker" row in settings.
    public static let iPhoneSpeaker = AudioOutput(uid: builtInSpeakerID, name: "Speaker", kind: .builtInSpeaker)

    public init(uid: String, name: String, kind: OutputKind) {
        self.uid = uid
        self.name = name
        self.kind = kind
    }
}

public struct AudioRoute: Hashable, Sendable {
    public var outputs: [AudioOutput]

    public init(outputs: [AudioOutput]) {
        self.outputs = outputs
    }

    public static let speaker = AudioRoute(
        outputs: [AudioOutput(uid: "Speaker", name: "Speaker", kind: .builtInSpeaker)]
    )

    /// True only if *every* output is a headphone, so a multi-route that includes a
    /// loudspeaker is never considered safe.
    public var isHeadphonesOnly: Bool {
        !outputs.isEmpty && outputs.allSatisfy(\.isHeadphone)
    }

    public var headphones: [AudioOutput] { outputs.filter(\.isHeadphone) }
}
