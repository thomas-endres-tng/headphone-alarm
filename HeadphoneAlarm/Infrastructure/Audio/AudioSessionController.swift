import AVFoundation

/// Owns the app's `AVAudioSession` configuration. `.playback` keeps working in the background
/// and with the Silent switch on; mixing keeps other apps' audio untouched while idle.
@MainActor
final class AudioSessionController {
    enum Mode { case idle, ringing }

    private let session = AVAudioSession.sharedInstance()
    private(set) var mode: Mode = .idle

    /// Re-activate after an interruption without downgrading a ringing session to idle.
    @discardableResult
    func reactivate() -> Bool { activate(mode) }

    @discardableResult
    func activate(_ mode: Mode) -> Bool {
        self.mode = mode
        let options: AVAudioSession.CategoryOptions = mode == .ringing ? [.duckOthers] : [.mixWithOthers]
        do {
            try session.setCategory(.playback, mode: .default, options: options)
            try session.setActive(true)
            return true
        } catch {
            Log.event(.audio, "session activation (\(mode)) failed: \(String(describing: error))")
            return false
        }
    }

    func deactivate() {
        // Deactivation fails only while I/O is running, in which case staying active is harmless.
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }
}
