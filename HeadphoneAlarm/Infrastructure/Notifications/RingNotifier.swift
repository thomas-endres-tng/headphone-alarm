import AlarmCore
import UserNotifications

/// Lock Screen notification with Stop / Snooze (or Repeat) while the app rings itself after
/// removing the iOS alarm alert (ring-handoff design D3). Silent: the tone plays elsewhere.
/// Notification actions are delivered to the app process, unlike Live Activity buttons.
@MainActor
final class RingNotifier: NSObject, RingNotifying {
    private enum Identifier {
        static let notification = "ringing"
        static let stop = "ring.stop"
        static let secondary = "ring.secondary"
        static let idKey = "alarmID"

        static func category(secondaryAction: String?) -> String {
            secondaryAction.map { "ring.\($0.lowercased())" } ?? "ring.stopOnly"
        }
    }

    private let center = UNUserNotificationCenter.current()
    private var handler: (@MainActor (UUID, RingNotificationAction) -> Void)?

    override init() {
        super.init()
        center.delegate = self
        center.setNotificationCategories([
            category(secondaryAction: RingKind.alarm.secondaryActionTitle),
            category(secondaryAction: RingKind.timer.secondaryActionTitle),
            category(secondaryAction: nil),
        ])
    }

    func requestAuthorization() async {
        do {
            let granted = try await center.requestAuthorization(options: [.alert])
            Log.event(.app, "notification permission \(granted ? "granted" : "denied")")
        } catch {
            Log.event(.app, "notification permission failed: \(String(describing: error))")
        }
    }

    func show(id: UUID, title: String, secondaryAction: String?) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = secondaryAction.map { "Press and hold for \($0) or Stop" } ?? "Press and hold for Stop"
        content.sound = nil
        content.interruptionLevel = .timeSensitive
        content.categoryIdentifier = Identifier.category(secondaryAction: secondaryAction)
        content.userInfo = [Identifier.idKey: id.uuidString]
        let request = UNNotificationRequest(identifier: Identifier.notification, content: content, trigger: nil)
        center.add(request) { error in
            if let error { Log.event(.app, "ringing notification failed: \(String(describing: error))") }
        }
    }

    func hide() {
        center.removeDeliveredNotifications(withIdentifiers: [Identifier.notification])
        center.removePendingNotificationRequests(withIdentifiers: [Identifier.notification])
    }

    func observe(_ handler: @escaping @MainActor (UUID, RingNotificationAction) -> Void) {
        self.handler = handler
    }

    private func category(secondaryAction: String?) -> UNNotificationCategory {
        let stop = UNNotificationAction(identifier: Identifier.stop, title: "Stop", options: [])
        let actions = secondaryAction.map {
            [UNNotificationAction(identifier: Identifier.secondary, title: $0, options: []), stop]
        } ?? [stop]
        return UNNotificationCategory(
            identifier: Identifier.category(secondaryAction: secondaryAction),
            actions: actions, intentIdentifiers: [], options: []
        )
    }

    private func received(actionIdentifier: String, alarmID: String?) {
        guard let id = alarmID.flatMap(UUID.init(uuidString:)) else { return }
        switch actionIdentifier {
        case Identifier.stop: handler?(id, .stop)
        case Identifier.secondary: handler?(id, .secondary)
        default: break // Tapping the notification opens the app, which shows the ringing view.
        }
    }
}

/// Completion-handler delegate that always completes on the main thread. The `async` variants
/// completed the response off the main thread, which UIKit asserts on — every tap on the
/// notification crashed the app (device crash reports 2026-12-19 12:38–14:06).
extension RingNotifier: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let action = response.actionIdentifier
        let id = response.notification.request.content.userInfo[Identifier.idKey] as? String
        // UIKit requires completion on the main thread; the handler itself is not Sendable.
        nonisolated(unsafe) let complete = completionHandler
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                Log.event(.app, "notification action \(action)")
                self.received(actionIdentifier: action, alarmID: id)
            }
            complete()
        }
    }

    /// In the foreground the full-screen ringing view is shown instead.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        nonisolated(unsafe) let complete = completionHandler
        DispatchQueue.main.async { complete([]) }
    }
}
