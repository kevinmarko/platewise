import Foundation
import HealthKit
import Observation
import PlatewiseKit

/// Reads other apps' workouts from Apple Health for History. Read only: nothing here is saved or backed up.
/// Health does not say whether reading was allowed: a refusal looks the same as having no workouts.
@MainActor @Observable
final class HealthWorkouts {
    enum State { case unavailable, off, on }
    private(set) var state: State = .off
    /// Newest first, without the ones Platewise saved. Empty while off.
    private(set) var workouts: [ExternalWorkout] = []
    private var loaded = false

    @ObservationIgnored private let model: AppModel
    @ObservationIgnored private let store = HKHealthStore()

    init(model: AppModel) { self.model = model }

    /// On, looked, and nothing to show.
    var foundNothing: Bool { state == .on && loaded && workouts.isEmpty }
    static let nothingFound = "No workouts from other apps in Apple Health were found. If you expected some, open the Settings app, then Privacy & Security, Health, Platewise, and check what it may read."

    private static var types: Set<HKObjectType> {
        [HKObjectType.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling),
         HKQuantityType(.distanceSwimming), HKQuantityType(.distanceWheelchair), HKQuantityType(.distanceDownhillSnowSports)]
    }

    /// Asks for read access, the only place that does, and turns the list on.
    func turnOn() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        do { try await store.requestAuthorization(toShare: [], read: Self.types) } catch { return }
        model.updateProfile { $0.showHealthWorkouts = true }
        await load()
    }
    func turnOff() {
        model.updateProfile { $0.showHealthWorkouts = false }
        clear(.off)
    }
    func load() async {
        guard HKHealthStore.isHealthDataAvailable() else { clear(.unavailable); return }
        guard model.profile?.showHealthWorkouts == true else { clear(.off); return }
        // Switched on by a backup from another iPhone: this one has not been asked, so it stays off until the button is used.
        let request = try? await store.statusForAuthorizationRequest(toShare: [], read: Self.types)
        if request == .shouldRequest { clear(.off); return }
        // Turned off while that was being asked.
        guard model.profile?.showHealthWorkouts == true else { return }
        state = .on
        // Nil when Health could not be read, for instance while the iPhone is locked; what is shown stays.
        guard let found = await read(), model.profile?.showHealthWorkouts == true else { return }
        let others = ExternalWorkout.others(found, appID: Bundle.main.bundleIdentifier ?? "", sessionIDs: Set(model.sessions.map { $0.id }))
            .sorted { $0.start > $1.start }
        if others != workouts { workouts = others }
        loaded = true
    }

    private func clear(_ to: State) {
        state = to
        loaded = false
        if !workouts.isEmpty { workouts = [] }
    }
    private func read() async -> [ExternalWorkout]? {
        await withCheckedContinuation { (done: CheckedContinuation<[ExternalWorkout]?, Never>) in
            let query = HKSampleQuery(sampleType: HKObjectType.workoutType(), predicate: nil, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, error in
                done.resume(returning: error == nil ? (samples ?? []).compactMap { $0 as? HKWorkout }.map { Self.entry($0) } : nil)
            }
            store.execute(query)
        }
    }
    /// Runs on a background queue.
    private nonisolated static func entry(_ w: HKWorkout) -> ExternalWorkout {
        let distances: [HKQuantityTypeIdentifier] = [.distanceWalkingRunning, .distanceCycling, .distanceSwimming, .distanceWheelchair, .distanceDownhillSnowSports]
        let summed = distances.compactMap { w.statistics(for: HKQuantityType($0))?.sumQuantity()?.doubleValue(for: .meter()) }.reduce(0, +)
        // Some apps save only a total, without the samples behind it.
        let meters = summed > 0 ? summed : w.totalDistance?.doubleValue(for: .meter())
        let energy = w.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity() ?? w.totalEnergyBurned
        return ExternalWorkout(id: w.uuid.uuidString, activity: w.workoutActivityType.rawValue, start: w.startDate, duration: w.duration,
                               meters: meters, activeKcal: energy?.doubleValue(for: .kilocalorie()),
                               source: w.sourceRevision.source.name, sourceID: w.sourceRevision.source.bundleIdentifier,
                               brand: w.metadata?[HKMetadataKeyWorkoutBrandName] as? String, externalID: w.metadata?[HKMetadataKeyExternalUUID] as? String)
    }
}
