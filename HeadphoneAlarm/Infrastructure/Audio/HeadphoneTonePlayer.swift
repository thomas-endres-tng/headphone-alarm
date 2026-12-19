import AlarmCore
import AVFoundation

/// Plays alarm tones — only on exactly the output `RingOutcomePolicy` decided (a device the user
/// checked in Settings).
@MainActor
final class HeadphoneTonePlayer: TonePlaying {
    private enum Fade {
        static let steps = 10
        static let stepDuration: Duration = .milliseconds(30)
    }

    private let session: AudioSessionController
    private var player: AVQueuePlayer?
    private var playingOn: AudioOutput?
    private var looper: AVPlayerLooper?
    private var routeObserver: NSObjectProtocol?
    private var timer: Task<Void, Never>?

    init(session: AudioSessionController) {
        self.session = session
        routeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                // Any route change away from the decided output (headphones unplugged → iOS
                // reroutes to the speaker; a Bluetooth speaker takes over …): stop first, the
                // ring controller then re-applies the policy.
                guard let self, let output = self.playingOn, !Self.isExactly(output) else { return }
                self.stop()
            }
        }
    }

    func play(_ tone: Tone, on output: AudioOutput, loop: Bool, duration: Duration?) {
        stop()
        // Defence in depth: the policy already decided, but the route may have changed since.
        guard Self.isExactly(output),
              let url = Bundle.main.url(forResource: tone.rawValue, withExtension: "caf"),
              session.activate(.ringing) else { return }

        let item = AVPlayerItem(url: url)
        let player = AVQueuePlayer()
        player.volume = 0
        if loop { looper = AVPlayerLooper(player: player, templateItem: item) } else { player.insert(item, after: nil) }
        self.player = player
        playingOn = output
        player.play()
        startTimer(fadeIn: player, stopAfter: duration)
    }

    func stop() {
        let wasPlaying = player != nil
        timer?.cancel()
        timer = nil
        player?.pause()
        player?.removeAllItems()
        looper = nil
        player = nil
        playingOn = nil
        // Back to the inaudible, mixable keep-alive configuration.
        if wasPlaying { session.activate(.idle) }
    }

    private static func isExactly(_ output: AudioOutput) -> Bool {
        let route = AVAudioRouteProvider.map(AVAudioSession.sharedInstance().currentRoute)
        return route.outputs.count == 1 && route.outputs[0].uid == output.uid
    }

    private func startTimer(fadeIn player: AVQueuePlayer, stopAfter duration: Duration?) {
        timer = Task { [weak self] in
            for step in 1...Fade.steps {
                guard (try? await Task.sleep(for: Fade.stepDuration)) != nil else { return }
                player.volume = Float(step) / Float(Fade.steps)
            }
            guard let duration, (try? await Task.sleep(for: duration)) != nil else { return }
            self?.stop()
        }
    }
}
