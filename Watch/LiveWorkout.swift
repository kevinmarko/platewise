import Foundation
import HealthKit

/// The Health side of a Watch workout: keeps the app running with the wrist down, reads the heart rate and saves the workout.
/// Everything here may fail or be refused without affecting logging.
@MainActor
final class LiveWorkout: NSObject {
    var onHeartRate: (Int) -> Void = { _ in }
    /// Called with every batch of samples, every few seconds.
    var onPulse: () -> Void = {}
    var onRunning: (Bool) -> Void = { _ in }
    /// Another app started a workout, or Health stopped this one.
    var onLost: () -> Void = {}
    private(set) var running = false { didSet { if running != oldValue { onRunning(running) } } }
    /// True while asking for permission, starting or recovering.
    private(set) var busy = false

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

    func begin(_ id: String, stillWanted: @escaping () -> Bool) {
        guard session == nil, !busy, lostId != id, HKHealthStore.isHealthDataAvailable() else { return }
        busy = true
        Task {
            let share: Set<HKSampleType> = [HKObjectType.workoutType()]
            let read: Set<HKObjectType> = [HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned)]
            // Shows a sheet the first time only.
            try? await store.requestAuthorization(toShare: share, read: read)
            busy = false
            if stillWanted() { startSession(id) }
        }
    }
    private func startSession(_ id: String) {
        guard session == nil else { return }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor
        guard let s = try? HKWorkoutSession(healthStore: store, configuration: configuration) else { return }
        attach(s)
        workoutId = id
        let now = Date()
        s.startActivity(with: now)
        builder?.beginCollection(withStart: now) { _, _ in }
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
    func recover(activeId: String?, endOf: @escaping (String) -> Date?, stillWanted: @escaping () -> Bool) {
        guard session == nil, !busy, HKHealthStore.isHealthDataAvailable() else { return }
        busy = true
        Task {
            let found = try? await store.recoverActiveWorkoutSession()
            busy = false
            guard let found else {
                if let activeId { begin(activeId, stillWanted: stillWanted) }
                return
            }
            attach(found)
            if let activeId, stillWanted() { workoutId = activeId; running = found.state == .running }
            else if let end = workoutId.flatMap(endOf) { finish(at: end) }
            else { discard() }
        }
    }

    /// Stops the session; Health saves the workout once it reports that it has stopped.
    func finish(at end: Date) {
        guard let session else { return }
        let end = max(end, session.startDate ?? end)
        switch session.state {
        case .running, .paused: session.stopActivity(with: end)
        case .stopped: save(end)
        default: discard()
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
        if let workoutId { metadata[HKMetadataKeyExternalUUID] = workoutId }
        session = nil; builder = nil; workoutId = nil; running = false
        Task {
            try? await b.addMetadata(metadata)
            do {
                try await b.endCollection(at: end)
                _ = try await b.finishWorkout()
            } catch {
                // No permission to save. The workout is still in Platewise.
            }
            s.end()
        }
    }
    private func changed(_ s: HKWorkoutSession, to state: HKWorkoutSessionState, at date: Date) {
        guard s === session else { return }
        switch state {
        case .running: running = true
        case .stopped: save(date)
        case .ended:
            // Not by us: finish() and discard() let go of the session first. Keep the part that was measured.
            lostId = workoutId
            save(date)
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
        if collectedTypes.contains(type), let q = workoutBuilder.statistics(for: type)?.mostRecentQuantity() {
            bpm = Int(q.doubleValue(for: HKUnit.count().unitDivided(by: .minute())).rounded())
        }
        let beats = bpm
        Task { @MainActor in
            if let beats { self.onHeartRate(beats) }
            self.onPulse()
        }
    }
    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}
