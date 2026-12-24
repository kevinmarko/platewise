import Foundation
import HealthKit
import PlatewiseKit

/// Writes finished workouts to Apple Health, unless the Watch does. Asks only for permission to write workouts and records no calories, because none were measured.
/// Editing or deleting a workout in Platewise later does not change the copy in Health.
@MainActor
final class HealthSaver {
    private let store = HKHealthStore()
    private let defaults = UserDefaults.standard
    /// Finished but not in Health yet.
    private var waiting: [String] { get { defaults.stringArray(forKey: "health.waiting") ?? [] } set { defaults.set(newValue, forKey: "health.waiting") } }
    private var saved: [String] { get { defaults.stringArray(forKey: "health.saved") ?? [] } set { defaults.set(newValue, forKey: "health.saved") } }

    func state(on: Bool) -> PhoneServices.HealthState {
        guard HKHealthStore.isHealthDataAvailable() else { return .unavailable }
        guard on else { return .off }
        switch store.authorizationStatus(for: HKObjectType.workoutType()) {
        case .sharingAuthorized: return .on
        case .sharingDenied: return .denied
        // Switched on by a backup from another iPhone; this one has not been asked yet.
        default: return .off
        }
    }
    /// False when the question could not be asked. The answer itself is in state(on:).
    func ask() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        let share: Set<HKSampleType> = [HKObjectType.workoutType()]
        do { try await store.requestAuthorization(toShare: share, read: []); return true } catch { return false }
    }
    func finished(_ s: Session) {
        guard !saved.contains(s.id), !waiting.contains(s.id) else { return }
        waiting.append(s.id)
    }
    func forgetWaiting() { waiting = [] }
    /// Opens the Watch app with a strength workout. Fails quietly without a Watch.
    func openWatchApp() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor
        try? await store.startWatchApp(toHandle: configuration)
    }

    /// Saves what is waiting and is this iPhone's to save (rule 10 in LiveLink). A workout is marked as saved before the attempt and unmarked if that fails,
    /// so a crash in between can lose a Health entry but never write two.
    func saveWaiting(_ find: (String) -> Session?, keeper: (Session) -> HealthKeeper, exercise: (String) -> Exercise?) async {
        for id in waiting {
            if let s = find(id), keeper(s) == .watch { continue }
            waiting.removeAll { $0 == id }
            guard !saved.contains(id), let s = find(id), let ended = s.endedAt, keeper(s) == .phone else { continue }
            saved.append(id)
            do { try await save(s, ended: ended, cardio: Cardio.mostly(s, exercise: exercise)) } catch { saved.removeAll { $0 == id }; waiting.append(id) }
        }
    }
    /// The same mapping as in the Watch app's LiveWorkout.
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
    private func save(_ s: Session, ended: Millis, cardio: (kind: CardioKind, outdoor: Bool)?) async throws {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = cardio.map { activity($0.kind) } ?? .traditionalStrengthTraining
        configuration.locationType = cardio?.outdoor == true ? .outdoor : .indoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
        let start = s.startedAt.date
        try await builder.beginCollection(at: start)
        try await builder.addMetadata([HKMetadataKeyExternalUUID: s.id, HKMetadataKeyWorkoutBrandName: "Platewise"])
        try await builder.endCollection(at: max(ended.date, start.addingTimeInterval(1)))
        // Returns nil without an error when it was saved while the iPhone is locked.
        _ = try await builder.finishWorkout()
    }
}
