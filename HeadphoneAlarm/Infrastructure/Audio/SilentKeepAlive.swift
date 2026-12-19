import AlarmCore
import AVFoundation

/// Loops an all-zero audio file so iOS keeps the app running in the background
/// (UIBackgroundModes = audio). Produces no audible output on any route.
@MainActor
final class SilentKeepAlive: KeepAliveControlling {
    private let session: AudioSessionController
    private var player: AVAudioPlayer?
    private var interruptionObserver: NSObjectProtocol?
    private var wantsActive = false

    init(session: AudioSessionController) {
        self.session = session
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let ended = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
                .flatMap(AVAudioSession.InterruptionType.init) == .ended
            MainActor.assumeIsolated {
                // After a phone call etc. the session must be re-activated to stay alive.
                if ended, let self, self.wantsActive { self.start() }
            }
        }
    }

    @discardableResult
    func setActive(_ active: Bool) -> Bool {
        wantsActive = active
        guard active else {
            player?.stop()
            player = nil
            session.deactivate()
            return true
        }
        return start()
    }

    @discardableResult
    private func start() -> Bool {
        guard session.activate(.idle) else { return false }
        if player == nil {
            guard let url = Bundle.main.url(forResource: "silence", withExtension: "caf"),
                  let silent = try? AVAudioPlayer(contentsOf: url) else { return false }
            silent.numberOfLoops = -1
            player = silent
        }
        return player?.play() ?? false
    }
}
