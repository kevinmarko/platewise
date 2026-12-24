import Foundation
import HealthKit
import PlatewiseKit

/// The Health side of a Watch workout: keeps the app running with the wrist down, reads the heart rate and saves the workout.
/// Everything here may fail or be refused without affecting logging.
@MainActor
final class LiveWorkout: NSObject {
    /// With the time it was measured.
    var onHeartRate: (Int, Date) -> Void = { _, _ in }
    var onPaused: () -> Void = {}
    /// Called with every batch of samples, every few seconds.
    var onPulse: () -> Void = {}
    var onRunning: (Bool) -> Void = { _ in }
    /// Another app started a workout, or Health stopped this one.
    var onLost: () -> Void = {}
    /// Whether a finished workout ended up in Health.
    var onSaved: (String, Bool) -> Void = { _, _ in }
    /// Only one device may save a workout (rule 10 in LiveLink).
    var maySave: (String) -> Bool = { _ in true }
    /// The kind of cardio the workout starting now mostly is; nil for strength. Health cannot change it afterwards.
    var cardio: () -> (kind: CardioKind, outdoor: Bool)? = { nil }
    private(set) var running = false { didSet { if running != oldValue { onRunning(running) } } }
    /// True while asking for permission, starting or recovering.
    private(set) var busy = false
    /// The lifter allowed this app to save workouts.
    var allowed: Bool { store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized }
    /// Nothing is being started, recorded or saved.
    var idle: Bool { session == nil && !busy && saving == nil }
    private var saving: String?

    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    /// The workout whose Health session ended early; not started again, which would end the other app's workout.
    private var lostId: String?
    /// The Platewise workout this session belongs to. Kept on disk to make sense of a recovered session.
    private var workoutId: String? {
        get { UserDefaults.standard.string(forKey: "live.workoutId") }
        set { UserDefaults.standard.set(newValue, forKey: "live.workoutId") }
    }

    /// A save began for this workout but the app was closed before the outcome was known.
    func wasSaving(_ id: String) -> Bool { UserDefaults.standard.string(forKey: "live.saving") == id }

    /// `from` is given when the lifter joins a workout that is already going on the iPhone.
    func begin(_ id: String, from: Date? = nil, stillWanted: @escaping () -> Bool) {
        guard session == nil, !busy, lostId != id, HKHealthStore.isHealthDataAvailable() else { return }
        busy = true
        Task {
            let share: Set<HKSampleType> = [HKObjectType.workoutType()]
            let read: Set<HKObjectType> = [HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned)]
            // Shows a sheet the first time only.
            try? await store.requestAuthorization(toShare: share, read: read)
            busy = false
            if stillWanted() { startSession(id, from: from) } else { onSaved(id, false) }
        }
    }
    private func startSession(_ id: String, from: Date?) {
        guard session == nil else { return }
        let configuration = HKWorkoutConfiguration()
        let cardio = cardio()
        configuration.activityType = cardio.map { activity($0.kind) } ?? .traditionalStrengthTraining
        configuration.locationType = cardio?.outdoor == true ? .outdoor : .indoor
        guard let s = try? HKWorkoutSession(healthStore: store, configuration: configuration) else { return }
        attach(s)
        workoutId = id
        let now = Date()
        s.startActivity(with: now)
        guard let b = builder else { return }
        // Health then shows the whole workout. If it does not accept a start in the past, the part from now on is recorded.
        b.beginCollection(withStart: from ?? now) { ok, _ in if !ok && from != nil { b.beginCollection(withStart: now) { _, _ in } } }
    }
    /// The same mapping as in the iPhone app's HealthSaver.
    private func activity(_ kind: CardioKind) -> HKWorkoutActivityType {
        switch kind {
        case .run: .running
        case .walk: .walking
        case .bike: .cycling
        case .row: .rowing
        case .elliptical: .elliptical
        case .stairs: .stairClimbing
        case .jumpRope: .jumpRope
        case .ski, .other: .mixedCardio
        }
    }
    private func attach(_ s: HKWorkoutSession) {
        let b = s.associatedWorkoutBuilder()
        b.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: s.workoutConfiguration)
        s.delegate = self
        b.delegate = self
        session = s
        builder = b
    }
    /// After a crash or relaunch. `activeId` is the workout still being logged; `endOf` gives the end of a finished one.
    func recover(activeId: String?, from: Date?, endOf: @escaping (String) -> Date?, stillWanted: @escaping () -> Bool) {
        guard session == nil, !busy, HKHealthStore.isHealthDataAvailable() else { return }
        busy = true
        Task {
            let found = try? await store.recoverActiveWorkoutSession()
            busy = false
            guard let found else {
                if let activeId { begin(activeId, from: from, stillWanted: stillWanted) }
                onRecovered()
                return
            }
            attach(found)
            if let activeId, stillWanted() { workoutId = activeId; running = found.state == .running }
            else if let id = workoutId, let end = endOf(id), maySave(id) { finish(id, at: end) }
            else { discard() }
            onRecovered()
        }
    }

    /// Called after `recover` looked for a session.
    var onRecovered: () -> Void = {}

    /// Stops the session; Health saves the workout once it reports that it has stopped. Always answered through `onSaved`.
    func finish(_ id: String, at end: Date) {
        guard let session else {
            // While permission is being asked, the answer comes from there.
            if !busy && saving != id { onSaved(id, false) }
            return
        }
        let end = max(end, session.startDate ?? end)
        switch session.state {
        case .running, .paused: session.stopActivity(with: end)
        case .stopped: save(end)
        default: discard(); onSaved(id, false)
        }
    }
    func discard() {
        guard let s = session, let b = builder else { return }
        session = nil; builder = nil; workoutId = nil; running = false
        b.discardWorkout()
        s.end()
    }
    private func save(_ end: Date) {
        guard let s = session, let b = builder else { return }
        var metadata: [String: Any] = [HKMetadataKeyWorkoutBrandName: "Platewise"]
        let id = workoutId
        if let id { metadata[HKMetadataKeyExternalUUID] = id }
        saving = id
        // Kept on disk: if the app dies now, a missing entry is better than two.
        UserDefaults.standard.set(id, forKey: "live.saving")
        session = nil; builder = nil; workoutId = nil; running = false
        Task {
            try? await b.addMetadata(metadata)
            var saved = allowed
            do {
                try await b.endCollection(at: end)
                _ = try await b.finishWorkout()
            } catch {
                // No permission to save. The workout is still in Platewise.
                saved = false
            }
            s.end()
            saving = nil
            if let id { onSaved(id, saved) }
            UserDefaults.standard.removeObject(forKey: "live.saving")
        }
    }
    private func changed(_ s: HKWorkoutSession, to state: HKWorkoutSessionState, at date: Date) {
        guard s === session else { return }
        switch state {
        case .running: running = true
        case .paused: onPaused()
        case .stopped: save(date)
        case .ended:
            // Not by us: finish() and discard() let go of the session first. Keep the part that was measured.
            lostId = workoutId
            if let id = workoutId, !maySave(id) { discard() } else { save(date) }
            onLost()
        default: break
        }
    }
}

// Called on background threads.
extension LiveWorkout: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        Task { @MainActor in self.changed(workoutSession, to: toState, at: date) }
    }
    /// Always followed by a change to .ended.
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: any Error) {}
}
extension LiveWorkout: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let type = HKQuantityType(.heartRate)
        var bpm: Int?
        var measured = Date()
        if collectedTypes.contains(type), let s = workoutBuilder.statistics(for: type), let q = s.mostRecentQuantity() {
            // Readings can arrive late, several at a time.
            measured = s.mostRecentQuantityDateInterval()?.end ?? measured
            bpm = Int(q.doubleValue(for: HKUnit.count().unitDivided(by: .minute())).rounded())
        }
        let beats = bpm, at = measured
        Task { @MainActor in
            if let beats { self.onHeartRate(beats, at) }
            self.onPulse()
        }
    }
    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}
