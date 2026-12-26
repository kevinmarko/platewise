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
    /// The workout in progress is on screen on the Watch too.
    private(set) var watchFollowing = false
    /// From the Watch, while both show the workout; nil when there was no reading for a while.
    private(set) var liveHeartRate: Int?

    /// Training day notifications. Kept in step with the settings from here.
    let reminders: TrainingReminders
    /// Other apps' workouts from Apple Health, for History.
    let healthWorkouts: HealthWorkouts

    @ObservationIgnored private let model: AppModel
    @ObservationIgnored private let healthSaver = HealthSaver()
    @ObservationIgnored private let activity = LiveActivityController()
    @ObservationIgnored private let alerts = RestAlerts()
    @ObservationIgnored private let watch = WatchLink()
    @ObservationIgnored private let live: LiveLink
    @ObservationIgnored private var heartTimeout: Task<Void, Never>?
    /// The last workout seen in progress, to notice a new one.
    @ObservationIgnored private var lastActive: String?
    @ObservationIgnored private var watchKnown = false
    @ObservationIgnored private var wipedAt: Double? = UserDefaults.standard.object(forKey: "wipedAt") as? Double

    /// Runs in App.init, also when the system launches the app in the background for a Live Activity button or for Watch data.
    init(model: AppModel) {
        self.model = model
        reminders = TrainingReminders(model: model)
        healthWorkouts = HealthWorkouts(model: model)
        live = LiveLink(model: model, me: .phone)
        lastActive = model.active?.id
        model.onWorkoutChange = { [weak self] _, _ in self?.workoutChanged() }
        model.onWipe = { [weak self] in self?.wiped() }
        model.onFinish = { [weak self] s in self?.finished(s) }
        model.onDataChange = { [weak self] in self?.dataChanged() }
        RestCommands.handler = { [weak self] command in await self?.run(command) }

        watch.payload = { [weak self] in self?.model.watchPayload() }
        watch.receive = { [weak self] s in self?.receive(s) ?? false }
        watch.onStatus = { [weak self] paired, installed in self?.watchPaired = paired; self?.watchInstalled = installed; self?.watchKnown = true }
        watch.wipedAt = { [weak self] in self?.wipedAt }
        watch.onLive = { [weak self] in self?.live.receive($0) }
        watch.onLiveFailed = { [weak self] in self?.live.resend(.queued) }
        watch.onReachable = { [weak self] near in if near { self?.live.hello() } else { self?.live.lostPeer(); self?.live.resend() } }
        watch.settle = { [weak self] in await self?.settle() }
        live.ignoreBefore = wipedAt ?? 0
        live.send = { [weak self] in self?.watch.sendLive($0, $1) }
        live.onPeer = { [weak self] in self?.readFollowing() }
        live.onHealth = { [weak self] in Task { await self?.saveToHealth() } }
        live.onHeart = { [weak self] _, bpm in self?.heart(bpm) }
        live.onRemote = { [weak self] event in
            // The Watch stops sending its own copy.
            if case .finished(let s) = event, s.source == "watch", self?.model.persist(s.id) == true { self?.watch.confirm(s.id) }
        }
        live.start()
        watch.onApplied = { [weak self] at in self?.lastWatchSync = at }
        watch.start()

        let center = NotificationCenter.default
        _ = center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.becameActive() }
        }
        _ = center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.watch.sendIfNeeded(); self?.live.here = false }
        }
        readHealth()
        showWorkout()
        reminders.refresh()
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
        reminders.refresh()
    }
    func syncWatchNow() { watch.send() }

    // MARK: Private
    private func becameActive() {
        live.here = true
        readHealth()
        alerts.forget()
        showWorkout()
        reminders.refresh()
        Task { alertsAllowed = await alerts.allowed(); await saveToHealth() }
    }
    private func dataChanged() {
        readHealth()
        showWorkout() // the unit or the sound setting may be different
        reminders.sync() // also after a restore or "Delete everything"
        watch.sendSoon()
    }
    private func workoutChanged() {
        live.localChange()
        if let s = model.active, s.id != lastActive {
            lastActive = s.id
            if !live.applying, model.profile?.openWatchApp == true, watchInstalled { Task { await healthSaver.openWatchApp() } }
        }
        readFollowing()
        showWorkout()
    }
    private func readFollowing() {
        let on = live.peerHere && model.active != nil
        if on != watchFollowing { watchFollowing = on }
        if !on { heartTimeout?.cancel(); if liveHeartRate != nil { liveHeartRate = nil } }
    }
    private func heart(_ bpm: Int) {
        if liveHeartRate != bpm { liveHeartRate = bpm }
        heartTimeout?.cancel()
        heartTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(30))
            if !Task.isCancelled { self?.liveHeartRate = nil }
        }
    }
    private func wiped() {
        let now = nowMs()
        wipedAt = now
        UserDefaults.standard.set(now, forKey: "wipedAt")
        live.ignoreBefore = now
        live.reset()
        healthSaver.forgetWaiting()
        watch.send()
    }
    private func finished(_ s: Session) {
        guard model.profile?.saveToHealth == true, health == .on || health == .denied else { return }
        healthSaver.finished(s)
        Task { await saveToHealth() }
    }
    private func receive(_ s: Session) -> Bool {
        // Sent before the Watch heard of "Delete Everything": taken note of, not stored.
        if let wipedAt, s.startedAt <= wipedAt { return true }
        // False when it was already here, which is fine. If it is still in progress here, the live link finishes it first and the Watch sends it again.
        if model.receive(s), let stored = model.session(s.id) { finished(stored) }
        return model.persist(s.id)
    }
    private func readHealth() {
        let now = healthSaver.state(on: model.profile?.saveToHealth == true)
        if now != health { health = now }
    }
    private func saveToHealth() async {
        guard health == .on else { return }
        await healthSaver.saveWaiting({ model.session($0) }, keeper: keeper, exercise: { model.exercise($0) })
    }
    private func keeper(_ s: Session) -> HealthKeeper {
        guard let k = live.keeper(s.id) else { return s.source == nil ? .phone : .watch }
        // Without a paired Watch there will be no answer.
        return k == .watch && watchKnown && !watchPaired ? .phone : k
    }
    /// A Live Activity button. Returns when the new state has reached the system, because the app may be suspended right after.
    private func run(_ command: RestCommand) async {
        switch command {
        case .add(let seconds): model.addRest(seconds)
        case .skip: model.skipRest()
        }
        await settle()
    }
    private func settle() async {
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
