import Foundation
import Observation
import PlatewiseKit
import UserNotifications

/// A repeating local notification on each picked training day. No delegate is needed: tapping one just opens the app.
/// It only ever touches the identifiers in TrainingDays.ids, so rest alerts are left alone.
@MainActor @Observable
final class TrainingReminders {
    /// Whether notifications are allowed; nil until the lifter has been asked.
    private(set) var allowed: Bool?
    /// The system's question is on screen.
    private(set) var asking = false

    @ObservationIgnored private let model: AppModel
    @ObservationIgnored private let center = UNUserNotificationCenter.current()
    /// What was last handed to the system; nil means unknown, so it is all scheduled again.
    @ObservationIgnored private var scheduled: [TrainingReminder]?
    @ObservationIgnored private var queue: Task<Void, Never>?

    init(model: AppModel) { self.model = model }

    /// Brings the system's list in line with the settings. Safe to call at any time.
    func sync() {
        let wanted = TrainingDays.reminders(model.profile)
        guard wanted != scheduled else { return }
        scheduled = wanted
        let before = queue
        queue = Task { [center] in
            await before?.value
            let unwanted = TrainingDays.ids.filter { id in !wanted.contains { $0.id == id } }
            center.removePendingNotificationRequests(withIdentifiers: unwanted)
            center.removeDeliveredNotifications(withIdentifiers: unwanted)
            // The same identifier replaces an older request.
            for reminder in wanted {
                let content = UNMutableNotificationContent()
                content.title = "Training day"
                content.body = "Today is one of your training days."
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: reminder.components, repeats: true)
                try? await center.add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
            }
        }
    }
    /// At launch and on return to the app: the permission may have been changed in the Settings app.
    func refresh() {
        scheduled = nil
        sync()
        Task { allowed = await permission() }
    }
    /// Asks for permission if never asked, then turns reminders on. They stay off when refused.
    func turnOn() async {
        guard !asking else { return }
        asking = true
        if await permission() == nil { _ = try? await center.requestAuthorization(options: [.alert, .sound]) }
        allowed = await permission()
        scheduled = nil
        if allowed == true { model.setTrainingReminders(true) }
        sync()
        asking = false
    }
    func turnOff() { model.setTrainingReminders(false) }

    private func permission() async -> Bool? {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: nil
        case .denied: false
        default: true
        }
    }
}
