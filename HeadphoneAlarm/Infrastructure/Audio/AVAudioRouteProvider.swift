import AlarmCore
import AVFoundation

@MainActor
final class AVAudioRouteProvider: AudioRouteProviding {
    private var observer: NSObjectProtocol?

    var currentRoute: AudioRoute {
        Self.map(AVAudioSession.sharedInstance().currentRoute)
    }

    func observe(_ handler: @escaping @MainActor (AudioRoute) -> Void) {
        observer = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let route = self.currentRoute
                Log.event(.audio, "route changed → \(Log.describe(route))")
                handler(route)
            }
        }
    }

    static func map(_ route: AVAudioSessionRouteDescription) -> AudioRoute {
        AudioRoute(outputs: route.outputs.map { port in
            AudioOutput(uid: port.uid, name: port.portName, kind: kind(of: port.portType))
        })
    }

    private static func kind(of type: AVAudioSession.Port) -> OutputKind {
        switch type {
        case .headphones: .wiredHeadphones
        case .bluetoothA2DP: .bluetoothA2DP
        case .bluetoothLE: .bluetoothLE
        case .bluetoothHFP: .bluetoothHFP
        case .usbAudio: .usbAudio
        case .builtInSpeaker: .builtInSpeaker
        case .builtInReceiver: .builtInReceiver
        case .airPlay: .airPlay
        case .carAudio: .carPlay
        case .HDMI: .hdmi
        case .lineOut: .lineOut
        default: .other
        }
    }
}
