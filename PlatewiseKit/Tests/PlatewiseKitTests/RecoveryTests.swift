import XCTest
@testable import PlatewiseKit

final class RecoveryTests: XCTestCase {
    private let hour: Millis = 3_600_000
    private let now: Millis = 1_800_000_000_000

    private let library = [
        Exercise(id: "press", name: "Press", pattern: .hPush, primary: [.chest], secondary: [.triceps], equipment: [.barbell], loading: .barbell, compound: true),
        Exercise(id: "pushdown", name: "Pushdown", pattern: .isolation, primary: [.triceps], equipment: [.cable], loading: .stack, compound: false),
    ]

    private func session(_ exercise: String = "press", sets: Int, hoursAgo: Double, warmups: Int = 0, logged: Bool = true, finished: Bool = true, timed: Bool = true) -> Session {
        let at = now - hoursAgo * hour
        let list = (0..<warmups).map { _ in SetLog(type: .warmup, weightKg: 20, reps: 10, done: true, completedAt: at) }
            + (0..<sets).map { _ in SetLog(weightKg: 60, reps: 8, done: logged, completedAt: timed ? at : nil) }
        return Session(name: "A", startedAt: at - hour, endedAt: finished ? at : nil, exercises: [SessionExercise(exerciseId: exercise, sets: list)])
    }
    private func estimate(_ sessions: [Session], active: Session? = nil) -> [Muscle: MuscleRecovery] {
        Dictionary(uniqueKeysWithValues: Recovery.estimate(sessions: sessions, active: active, library: library, now: now).map { ($0.muscle, $0) })
    }

    func testNoHistoryLeavesEverythingReady() {
        let all = Recovery.estimate(sessions: [], library: library, now: now)
        XCTAssertEqual(all.map(\.muscle), Muscle.allCases)
        XCTAssertTrue(all.allSatisfy { $0.state == .ready && $0.lastTrained == nil })
        XCTAssertEqual(Recovery.untrained(all).count, Muscle.allCases.count)
        XCTAssertTrue(Recovery.recovering(all).isEmpty)
        XCTAssertEqual(all[0].history(now: now), "Not trained yet")
        XCTAssertEqual(Recovery.readyLine(all), "Ready to train: all your main muscles.")
    }

    func testEightHoursPerSetAndHalfForHelpers() {
        let m = estimate([session(sets: 6, hoursAgo: 0)])
        XCTAssertEqual(m[.chest]!.hoursLeft, 48, accuracy: 0.001)
        XCTAssertEqual(m[.chest]!.state, .recovering)
        XCTAssertEqual(m[.chest]!.status, "Recovering, about 2 days")
        XCTAssertEqual(m[.triceps]!.hoursLeft, 24, accuracy: 0.001)
        XCTAssertEqual(m[.triceps]!.lastSets, 3)
        XCTAssertEqual(m[.triceps]!.state, .soon)
        XCTAssertEqual(m[.triceps]!.status, "Recovering, about 1 day")
        XCTAssertEqual(m[.quads]!.status, "Ready")
    }

    func testTimeCountsDown() {
        let m = estimate([session(sets: 3, hoursAgo: 19)])
        XCTAssertEqual(m[.chest]!.hoursLeft, 5, accuracy: 0.001)
        XCTAssertEqual(m[.chest]!.status, "Recovering, about 5 hours")
        let later = estimate([session(sets: 3, hoursAgo: 24)])
        XCTAssertEqual(later[.chest]!.state, .ready)
        XCTAssertNotNil(later[.chest]!.lastTrained)
    }

    func testWarmupsAndUnloggedSetsDoNotCount() {
        XCTAssertNil(estimate([session(sets: 0, hoursAgo: 1, warmups: 4)])[.chest]!.lastTrained)
        XCTAssertNil(estimate([session(sets: 4, hoursAgo: 1, logged: false)])[.chest]!.lastTrained)
        XCTAssertEqual(estimate([session(sets: 2, hoursAgo: 0, warmups: 4)])[.chest]!.hoursLeft, 16, accuracy: 0.001)
    }

    func testRemovedExerciseIsSkipped() {
        XCTAssertNil(estimate([session("gone", sets: 4, hoursAgo: 1)])[.chest]!.lastTrained)
    }

    func testSetsAddUpAcrossWorkoutsAndExercises() {
        // 6 sets 24 h ago leave 24 h; 3 more add 24 h. Order of the history must not matter.
        let old = session(sets: 6, hoursAgo: 24), new = session(sets: 3, hoursAgo: 0)
        XCTAssertEqual(estimate([new, old])[.chest]!.hoursLeft, 48, accuracy: 0.001)
        XCTAssertEqual(estimate([old, new])[.chest]!.hoursLeft, 48, accuracy: 0.001)
        // An old workout that had run out adds nothing.
        XCTAssertEqual(estimate([session(sets: 3, hoursAgo: 0), session(sets: 6, hoursAgo: 200)])[.chest]!.hoursLeft, 24, accuracy: 0.001)
        var both = session(sets: 4, hoursAgo: 0)
        both.exercises.append(SessionExercise(exerciseId: "pushdown", sets: session(sets: 3, hoursAgo: 0).exercises[0].sets))
        XCTAssertEqual(estimate([both])[.triceps]!.lastSets, 5)
        XCTAssertEqual(estimate([both])[.triceps]!.hoursLeft, 40, accuracy: 0.001)
    }

    func testCappedAtFourDays() {
        let m = estimate([session(sets: 30, hoursAgo: 1), session(sets: 30, hoursAgo: 2)])
        XCTAssertEqual(m[.chest]!.hoursLeft, 95, accuracy: 0.001)
        XCTAssertEqual(m[.chest]!.status, "Recovering, about 4 days")
    }

    func testWorkoutInProgressCountsItsLoggedSets() {
        let active = session(sets: 3, hoursAgo: 0, finished: false)
        XCTAssertEqual(estimate([], active: active)[.chest]!.hoursLeft, 24, accuracy: 0.001)
    }

    func testSetsWithoutATimeUseTheWorkoutAndNeverTheFuture() {
        XCTAssertEqual(estimate([session(sets: 3, hoursAgo: 4, timed: false)])[.chest]!.hoursLeft, 20, accuracy: 0.001)
        XCTAssertEqual(estimate([session(sets: 3, hoursAgo: -100)])[.chest]!.hoursLeft, 24, accuracy: 0.001)
    }

    func testHistoryWords() {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let noon = ISO8601DateFormatter().date(from: "2026-12-24T12:00:00Z")!.ms
        func text(_ hoursAgo: Double, _ sets: Double = 4.5) -> String {
            MuscleRecovery(muscle: .chest, lastTrained: noon - hoursAgo * hour, lastSets: sets, hoursLeft: 0).history(now: noon, calendar: utc)
        }
        XCTAssertEqual(text(2), "Last trained today, 4.5 sets")
        XCTAssertEqual(text(13, 1), "Last trained yesterday, 1 set")
        XCTAssertEqual(text(72), "Last trained 3 days ago, 4.5 sets")
        XCTAssertEqual(text(24 * 20), "Last trained 2 weeks ago, 4.5 sets")
        XCTAssertEqual(text(24 * 95), "Last trained 3 months ago, 4.5 sets")
    }

    func testListsAndReadyLine() {
        let all = Recovery.estimate(sessions: [session(sets: 6, hoursAgo: 0), session("pushdown", sets: 1, hoursAgo: 300)], library: library, now: now)
        XCTAssertEqual(Recovery.recovering(all).map(\.muscle), [.triceps, .chest])
        XCTAssertTrue(Recovery.rested(all).isEmpty)
        XCTAssertTrue(Recovery.readyLine(all).hasPrefix("Ready to train: upper back, lats,"))
        XCTAssertFalse(Recovery.readyLine(all).contains("chest"))
        let everything = K.majorMuscles.map { MuscleRecovery(muscle: $0, lastTrained: now, lastSets: 3, hoursLeft: $0 == .core ? 5 : 30) }
        XCTAssertEqual(Recovery.readyLine(everything), "Your main muscles are still recovering. Next up: core, about 5 hours.")
    }

    @MainActor func testModelIncludesTheWorkoutInProgress() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pw-recovery-\(uid())")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        let model = AppModel(storage: Storage(root: dir))
        model.saveProfile(Profile())
        model.addRoutine(Routine(id: "r", name: "Press", goal: .general, days: [RoutineDay(id: "d", name: "A", exercises: [
            RoutineExercise(exerciseId: "barbell-bench-press", sets: 3, repLo: 8, repHi: 10, rir: 2, restSec: 120)])]))
        try model.startWorkout(routineId: "r", dayId: "d")
        XCTAssertTrue(model.muscleRecovery().allSatisfy { $0.lastTrained == nil })
        XCTAssertFalse(model.logCurrentSetFromShortcut().text.isEmpty)
        let chest = model.muscleRecovery().first { $0.muscle == .chest }
        XCTAssertNotNil(chest?.lastTrained)
    }
}
