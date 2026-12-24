import Foundation
import PlatewiseKit
import UserNotifications
import WatchKit

/// Taps the wrist when a rest ends. During a Health workout session the app keeps running with the wrist down, so a timer is enough.
/// Without one (no Health permission) a notification does the job instead.
@MainActor
final class RestBuzzer {
    /// True from the start of a rest until it is over.
    var onChange: (Bool) -> Void = { _ in }
    private var end: Millis?
    private var timer: Timer?
    private let note = "rest-over"

    func set(_ rest: RestState?) {
        let new = rest.flatMap { $0.isOver() ? nil : $0.endsAt }
        guard new != end else { return }
        timer?.invalidate(); timer = nil
        end = new
        onChange(new != nil)
        guard let new else { return }
        let t = Timer(fire: new.date, interval: 0, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.check() } }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }
    /// Also called with every heart rate reading and when the wrist is raised, in case the timer was held up. Buzzes once per rest.
    func check() {
        guard let e = end, nowMs() >= e - 20 else { return }
        timer?.invalidate(); timer = nil
        end = nil
        // Long after the fact a tap would only confuse.
        if nowMs() - e < 5000 {
            SpeechReader.shared.makeRoom()
            WKInterfaceDevice.current().play(.notification)
        }
        onChange(false)
    }

    /// `needed` is false while a workout session keeps the app running. Not shown while the app is in front.
    func scheduleNote(needed: Bool, body: String) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [note])
        guard needed, let e = end else { return }
        Task { [note] in
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true, self.end == e else { return }
            let content = UNMutableNotificationContent()
            content.title = "Rest over"
            content.body = body
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(0.1, e.date.timeIntervalSinceNow), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: note, content: content, trigger: trigger))
            if self.end != e { center.removePendingNotificationRequests(withIdentifiers: [note]) }
        }
    }
}
