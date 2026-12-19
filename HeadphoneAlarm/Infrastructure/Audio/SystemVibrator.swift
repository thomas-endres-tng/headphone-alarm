import AlarmCore
import AudioToolbox

/// Repeats the system vibration. AudioToolbox is used because Core Haptics does not run in
/// the background, while system sounds do as long as our audio session is active.
@MainActor
final class SystemVibrator: Vibrating {
    private var task: Task<Void, Never>?

    func start() {
        guard task == nil else { return }
        task = Task {
            while !Task.isCancelled {
                AudioServicesPlayAlertSound(kSystemSoundID_Vibrate)
                try? await Task.sleep(for: RingingConstants.vibrationInterval)
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }
}
