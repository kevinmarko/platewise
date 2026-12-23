import SwiftUI
import PlatewiseKit

/// Connects AppModel to Health, the Lock Screen, notifications and the Watch. Contract; the platform agent fills it in.
@MainActor @Observable
final class PhoneServices {
    enum HealthState { case unavailable, off, on, denied }
    private(set) var health: HealthState = .off
    private(set) var watchPaired = false
    private(set) var watchInstalled = false
    private(set) var lastWatchSync: Date?
    /// Notifications the lifter has allowed; nil until known.
    private(set) var alertsAllowed: Bool?
    init(model: AppModel) {}
    /// Asks for permission and turns saving on.
    func turnOnHealth() async {}
    func turnOffHealth() {}
    /// Ask in context, the first time a rest timer starts.
    func askForAlerts() async {}
    func syncWatchNow() {}
}
