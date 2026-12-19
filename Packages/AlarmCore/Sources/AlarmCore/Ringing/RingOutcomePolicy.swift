import Foundation

public enum RingOutcome: Hashable, Sendable {
    case playTone(Tone, on: AudioOutput)
    case vibrate
    case silent
}

/// The single place that decides whether alarm audio may be played.
/// A `.playTone` outcome is only ever produced for an active output permitted by the device selection.
public enum RingOutcomePolicy {
    public static func outcome(
        sound: AlarmSound,
        route: AudioRoute,
        settings: AlarmSettings
    ) -> RingOutcome {
        guard let output = previewOutput(route: route, settings: settings) else {
            return settings.fallback == .doNothing ? .silent : .vibrate
        }
        switch sound {
        case .tone(let tone): return .playTone(tone, on: output)
        case .none: return .vibrate
        }
    }

    /// Output that may play a tone right now (ringing, sound picker, test sound), or `nil`.
    public static func previewOutput(route: AudioRoute, settings: AlarmSettings) -> AudioOutput? {
        settings.permittedOutput(in: route)
    }
}
