import Foundation
import UserNotifications

/// One local notification at the end of a rest. No notification delegate is set, so iOS does not show it while the app is in front.
/// It is a normal alert: the time-sensitive level needs an entitlement.
@MainActor
final class RestAlerts {
    private let id = "rest-over"
    private let center = UNUserNotificationCenter.current()
    /// What is scheduled now; nil means unknown, so leftovers from an earlier run get cleared.
    private var scheduled: String?
    private var queue: Task<Void, Never>?

    func set(end: Date?, body: String, sound: Bool) {
        let end = end.flatMap { $0.timeIntervalSinceNow > 0 ? $0 : nil }
        let key = end.map { "\($0.timeIntervalSince1970)|\(body)|\(sound)" } ?? ""
        guard key != scheduled else { return }
        scheduled = key
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
        guard let end else { enqueue { [center, id] in center.removePendingNotificationRequests(withIdentifiers: [id]) }; return }
        let content = UNMutableNotificationContent()
        content.title = "Rest over"
        content.body = body
        content.sound = sound ? .default : nil
        enqueue { [center, id] in
            // Worked out here, in case the queue was held up. The same identifier replaces an older request.
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(0.1, end.timeIntervalSinceNow), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }
    /// nil until the lifter has been asked.
    func allowed() async -> Bool? {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: nil
        case .denied: false
        default: true
        }
    }
    func ask() async {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        scheduled = nil
    }
    /// Schedule again at the next call, in case the permission was changed in Settings.
    func forget() { scheduled = nil }
    func settle() async { await queue?.value }

    private func enqueue(_ work: @escaping () async -> Void) {
        let before = queue
        queue = Task { await before?.value; await work() }
    }
}
