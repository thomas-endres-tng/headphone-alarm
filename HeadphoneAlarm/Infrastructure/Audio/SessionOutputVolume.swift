import AlarmCore
import AVFoundation

/// Reads the current output volume (0…1). Apps cannot set it — see alarm-volume design.
@MainActor
final class SessionOutputVolume: DeviceVolumeReading {
    var outputVolume: Double { Double(AVAudioSession.sharedInstance().outputVolume) }
}
