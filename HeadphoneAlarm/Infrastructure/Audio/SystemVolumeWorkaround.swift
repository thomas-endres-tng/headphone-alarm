import AlarmCore
import AVFoundation
import MediaPlayer
import UIKit

/// ⚠️ Documented exception to AGENTS.md non-negotiable 5 (alarm-volume design D1b).
/// iOS has no public API to set the device volume. The user explicitly wants full-volume alarms
/// even with a low sleeping volume, so this sets the slider inside an off-screen `MPVolumeView`
/// (undocumented behaviour, used by common alarm apps). May stop working in a future iOS; the
/// core then falls back to a digital boost. Keep this the ONLY place that does it.
@MainActor
final class SystemVolumeWorkaround: SystemVolumeControlling {
    /// iOS may drop a change made while the audio session is being reconfigured (e.g. the restore
    /// right as the tone stops), so every change is verified and re-applied.
    private enum Verify {
        static let interval: Duration = .milliseconds(300)
        static let attempts = 6
        static let tolerance: Float = 0.02
    }

    private var volumeView: MPVolumeView?
    private var verification: Task<Void, Never>?

    /// Call once a window exists (app start); the slider is only populated inside a window.
    func install() {
        guard volumeView == nil else { return }
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first
        guard let window else {
            Log.event(.audio, "volume workaround: no window yet")
            return
        }
        let view = MPVolumeView(frame: CGRect(x: -1000, y: -1000, width: 1, height: 1))
        // Not hidden (hidden views stop working) but invisible; also suppresses the volume HUD.
        view.alpha = 0.01
        window.addSubview(view)
        volumeView = view
    }

    func setSystemVolume(_ volume: Double) -> Bool {
        install()
        guard let slider = volumeView?.subviews.lazy.compactMap({ $0 as? UISlider }).first else {
            Log.event(.audio, "volume workaround unavailable → boost")
            return false
        }
        let target = Float(volume)
        slider.value = target
        Log.event(.audio, "system volume → \(Int(volume * 100))% (workaround)")
        verification?.cancel()
        verification = Task {
            for attempt in 1...Verify.attempts {
                guard (try? await Task.sleep(for: Verify.interval)) != nil else { return }
                let actual = AVAudioSession.sharedInstance().outputVolume
                if abs(actual - target) <= Verify.tolerance {
                    Log.event(.audio, "system volume is now \(Int(actual * 100))%")
                    return
                }
                Log.event(.audio, "system volume is \(Int(actual * 100))%, not \(Int(volume * 100))% → re-apply (\(attempt))")
                slider.value = target
            }
            Log.event(.audio, "system volume could not be set to \(Int(volume * 100))%")
        }
        return true
    }
}
