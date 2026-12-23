import PlatewiseKit
import SwiftUI
import UIKit

/// Connects AppModel to Health, the Lock Screen, notifications and the Watch.
@MainActor @Observable
final class PhoneServices {
    enum HealthState { case unavailable, off, on, denied }
    private(set) var health: HealthState = .off
    private(set) var watchPaired = false
    private(set) var watchInstalled = false
    /// When the data now on the Watch left this iPhone; the Watch confirms it.
    private(set) var lastWatchSync: Date?
    /// Notifications the lifter has allowed; nil until known.
    private(set) var alertsAllowed: Bool?

    @ObservationIgnored private let model: AppModel
    @ObservationIgnored private let healthSaver = HealthSaver()
    @ObservationIgnored private let activity = LiveActivityController()
    @ObservationIgnored private let alerts = RestAlerts()
    @ObservationIgnored private let watch = WatchLink()

    /// Runs in App.init, also when the system launches the app in the background for a Live Activity button or for Watch data.
    init(model: AppModel) {
        self.model = model
        model.onWorkoutChange = { [weak self] _, _ in self?.showWorkout() }
        model.onFinish = { [weak self] s in self?.finished(s) }
        model.onDataChange = { [weak self] in self?.dataChanged() }
        RestCommands.handler = { [weak self] command in await self?.run(command) }

        watch.payload = { [weak self] in self?.model.watchPayload() }
        watch.receive = { [weak self] s in self?.receive(s) ?? false }
        watch.onStatus = { [weak self] paired, installed in self?.watchPaired = paired; self?.watchInstalled = installed }
        watch.onApplied = { [weak self] at in self?.lastWatchSync = at }
        watch.start()

        let center = NotificationCenter.default
        _ = center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.becameActive() }
        }
        _ = center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.watch.sendIfNeeded() }
        }
        readHealth()
        showWorkout()
    }

    /// Asks for permission and turns saving on.
    func turnOnHealth() async {
        guard await healthSaver.ask() else { readHealth(); return }
        // Stays on when permission is refused: allowing it later in the Health app is then enough.
        model.updateProfile { $0.saveToHealth = true }
        readHealth()
        await saveToHealth()
    }
    func turnOffHealth() {
        healthSaver.forgetWaiting()
        model.updateProfile { $0.saveToHealth = false }
        readHealth()
    }
    /// Ask in context, the first time a rest timer starts.
    func askForAlerts() async {
        await alerts.ask()
        alertsAllowed = await alerts.allowed()
        showWorkout()
    }
    func syncWatchNow() { watch.send() }

    // MARK: Private
    private func becameActive() {
        readHealth()
        alerts.forget()
        showWorkout()
        Task { alertsAllowed = await alerts.allowed(); await saveToHealth() }
    }
    private func dataChanged() {
        readHealth()
        showWorkout() // the unit or the sound setting may be different
        watch.sendSoon()
    }
    private func finished(_ s: Session) {
        guard model.profile?.saveToHealth == true, health == .on || health == .denied else { return }
        healthSaver.finished(s)
        Task { await saveToHealth() }
    }
    private func receive(_ s: Session) -> Bool {
        _ = model.receive(s) // false when it was already here, which is fine
        return model.session(s.id) != nil && model.saveError == nil
    }
    private func readHealth() {
        let now = healthSaver.state(on: model.profile?.saveToHealth == true)
        if now != health { health = now }
    }
    private func saveToHealth() async {
        guard health == .on else { return }
        await healthSaver.saveWaiting { model.session($0) }
    }
    /// A Live Activity button. Returns when the new state has reached the system, because the app may be suspended right after.
    private func run(_ command: RestCommand) async {
        switch command {
        case .add(let seconds): model.addRest(seconds)
        case .skip: model.skipRest()
        }
        await activity.settle()
        await alerts.settle()
    }
    private func showWorkout() {
        guard let s = model.active else {
            activity.end()
            alerts.set(end: nil, body: "", sound: false)
            return
        }
        let now = WorkoutNow(s, model: model)
        let end = model.rest?.endsAt.date
        let start = model.rest.map { ($0.endsAt - Double($0.total) * 1000).date }
        let state = WorkoutActivityAttributes.ContentState(exercise: now.exercise, position: now.position, count: now.count, target: now.target, restStart: start, restEnd: end)
        activity.show(s, state: state, accent: model.profile?.accent ?? .red)
        alerts.set(end: end, body: now.sentence, sound: model.profile?.sound ?? true)
    }
}
