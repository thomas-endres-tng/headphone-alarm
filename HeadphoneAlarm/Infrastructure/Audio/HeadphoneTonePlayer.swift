import AlarmCore
import AVFoundation

/// Plays alarm tones — only on exactly the output `RingOutcomePolicy` decided (a device the user
/// checked in Settings). AVAudioEngine instead of AVPlayer so the gain can exceed 1 (digital
/// boost when the device volume cannot be raised — alarm-volume design D1c).
@MainActor
final class HeadphoneTonePlayer: TonePlaying {
    private enum Fade {
        static let steps = 10
        static let stepDuration: Duration = .milliseconds(30)
    }

    /// iOS refuses our session while its own alarm alert still holds the audio (device log
    /// 2026-12-19 14:10): keep retrying instead of silently giving up.
    private enum Retry {
        static let interval: Duration = .milliseconds(500)
        static let attempts = 60
    }

    private struct Request {
        let tone: Tone
        let output: AudioOutput
        let loop: Bool
        let duration: Duration?
        let volume: Double
    }

    private let session: AudioSessionController
    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private let eq = AVAudioUnitEQ(numberOfBands: 0)
    private var buffers: [Tone: AVAudioPCMBuffer] = [:]
    private var playingOn: AudioOutput?
    private var current: (tone: Tone, output: AudioOutput, loop: Bool, volume: Double)?
    private var routeObserver: NSObjectProtocol?
    private var interruptionObserver: NSObjectProtocol?
    private var resetObserver: NSObjectProtocol?
    private var configurationObserver: NSObjectProtocol?
    private var timer: Task<Void, Never>?
    private var pending: Request?
    private var retryTask: Task<Void, Never>?

    init(session: AudioSessionController) {
        self.session = session
        engine.attach(node)
        engine.attach(eq)
        observeRouteChanges()
        observeInterruptions()
    }

    func play(_ tone: Tone, on output: AudioOutput, loop: Bool, duration: Duration?, volume: Double) {
        stop()
        // Defence in depth: the policy already decided, but the route may have changed since.
        guard Self.isExactly(output) else {
            Log.event(.audio, "refused to play \(tone.rawValue): live route is not exactly \(output.name)")
            return
        }
        attempt(Request(tone: tone, output: output, loop: loop, duration: duration, volume: volume))
    }

    private func attempt(_ request: Request) {
        if start(request) {
            pending = nil
            retryTask?.cancel()
            retryTask = nil
            return
        }
        pending = request
        Log.event(.audio, "could not start \(request.tone.rawValue) yet → retrying")
        guard retryTask == nil else { return }
        retryTask = Task { [weak self] in
            for _ in 0..<Retry.attempts {
                guard (try? await Task.sleep(for: Retry.interval)) != nil,
                      let self, let request = self.pending else { return }
                guard Self.isExactly(request.output) else { continue }
                if self.start(request) {
                    self.pending = nil
                    self.retryTask = nil
                    return
                }
            }
            Log.event(.audio, "gave up starting the tone after \(Retry.attempts) attempts")
            self?.retryTask = nil
        }
    }

    /// One attempt to start playback; false if iOS refused (session or engine).
    private func start(_ request: Request) -> Bool {
        guard let buffer = buffer(for: request.tone), session.activate(.ringing) else { return false }
        engine.connect(node, to: eq, format: buffer.format)
        engine.connect(eq, to: engine.mainMixerNode, format: buffer.format)
        // Gain ≤ 1 via the mixer, > 1 via the EQ's global gain (dB).
        eq.globalGain = request.volume > 1 ? Float(20 * log10(request.volume)) : 0
        engine.mainMixerNode.outputVolume = 0
        do {
            try engine.start()
        } catch {
            Log.event(.audio, "engine start failed: \(String(describing: error))")
            return false
        }
        node.scheduleBuffer(buffer, at: nil, options: request.loop ? .loops : [])
        node.play()
        playingOn = request.output
        current = request.loop ? (request.tone, request.output, request.loop, request.volume) : nil
        Log.event(.audio, "playing \(request.tone.rawValue) on \(request.output.name)\(request.loop ? " (loop)" : "") at gain \(Int(request.volume * 100))%")
        startTimer(fadeTo: Float(min(request.volume, 1)), stopAfter: request.duration)
        healthCheck(after: [.seconds(1), .seconds(5)])
        return true
    }

    /// Diagnostics: is it *really* audible? (On-device: "playing" logged, nothing heard.)
    private func healthCheck(after delays: [Duration]) {
        Task { [weak self] in
            var elapsed: Duration = .zero
            for delay in delays {
                try? await Task.sleep(for: delay - elapsed)
                elapsed = delay
                guard let self, self.playingOn != nil else { return }
                let session = AVAudioSession.sharedInstance()
                let route = Log.describe(AVAudioRouteProvider.map(session.currentRoute))
                Log.event(.audio, "health +\(delay): engine \(self.engine.isRunning ? "running" : "STOPPED"), node \(self.node.isPlaying ? "playing" : "NOT playing"), mixer \(Int(self.engine.mainMixerNode.outputVolume * 100))%, device volume \(Int(session.outputVolume * 100))%, route \(route), category \(session.category.rawValue) \(session.categoryOptions.rawValue)")
            }
        }
    }

    func stop() {
        let wasPlaying = playingOn != nil
        pending = nil
        retryTask?.cancel()
        retryTask = nil
        timer?.cancel()
        timer = nil
        node.stop()
        engine.stop()
        playingOn = nil
        current = nil
        if wasPlaying {
            Log.event(.audio, "tone stopped")
            // Back to the inaudible, mixable keep-alive configuration.
            session.activate(.idle)
        }
    }

    private func buffer(for tone: Tone) -> AVAudioPCMBuffer? {
        if let cached = buffers[tone] { return cached }
        guard let url = Bundle.main.url(forResource: tone.rawValue, withExtension: "caf"),
              let file = try? AVAudioFile(forReading: url),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil else {
            Log.event(.audio, "could not load \(tone.rawValue)")
            return nil
        }
        buffers[tone] = buffer
        return buffer
    }

    private func observeRouteChanges() {
        routeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                // Any route change away from the decided output (headphones unplugged → iOS
                // reroutes to the speaker; a Bluetooth speaker takes over …): stop first, the
                // ring controller then re-applies the policy.
                guard let self, let output = self.playingOn, !Self.isExactly(output) else { return }
                Log.event(.audio, "route left \(output.name) while playing → stop")
                self.stop()
            }
        }
        configurationObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                // The engine stops itself on configuration changes; resume if still on our route.
                guard let self, let current = self.current, Self.isExactly(current.output) else { return }
                Log.event(.audio, "engine configuration changed → restart")
                self.play(current.tone, on: current.output, loop: current.loop, duration: nil, volume: current.volume)
            }
        }
    }

    /// A phone call, Siri or another app can interrupt us; iOS then stops our engine without
    /// telling the ring controller. An alarm must keep ringing, so resume when it ends.
    private func observeInterruptions() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
                .flatMap(AVAudioSession.InterruptionType.init)
            MainActor.assumeIsolated { self?.interruption(type) }
        }
        resetObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let current = self.current else { return }
                Log.event(.audio, "media services reset while playing → restart")
                self.play(current.tone, on: current.output, loop: current.loop, duration: nil, volume: current.volume)
            }
        }
    }

    private func interruption(_ type: AVAudioSession.InterruptionType?) {
        if type == .ended, playingOn == nil, let request = pending {
            Log.event(.audio, "interruption ended → start pending \(request.tone.rawValue)")
            attempt(request)
            return
        }
        guard let output = playingOn else { return }
        switch type {
        case .began:
            Log.event(.audio, "interrupted while playing on \(output.name)")
        case .ended:
            guard session.activate(.ringing), Self.isExactly(output), (try? engine.start()) != nil else {
                Log.event(.audio, "interruption ended, but \(output.name) is no longer the route → stop")
                stop()
                return
            }
            node.play()
            Log.event(.audio, "interruption ended → resume on \(output.name)")
        default:
            break
        }
    }

    private static func isExactly(_ output: AudioOutput) -> Bool {
        let route = AVAudioRouteProvider.map(AVAudioSession.sharedInstance().currentRoute)
        return route.outputs.count == 1 && route.outputs[0].uid == output.uid
    }

    private func startTimer(fadeTo volume: Float, stopAfter duration: Duration?) {
        let mixer = engine.mainMixerNode
        timer = Task { [weak self] in
            for step in 1...Fade.steps {
                guard (try? await Task.sleep(for: Fade.stepDuration)) != nil else { return }
                mixer.outputVolume = volume * Float(step) / Float(Fade.steps)
            }
            guard let duration, (try? await Task.sleep(for: duration)) != nil else { return }
            self?.stop()
        }
    }
}
