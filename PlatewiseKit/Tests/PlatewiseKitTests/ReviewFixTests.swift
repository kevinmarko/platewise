import Foundation
import XCTest
@testable import PlatewiseKit

/// Tests for the bugs found in the December 2026 code review.
final class ReviewFixTests: XCTestCase {
    private func exercise(_ id: String) -> Exercise { Library.builtIn.first { $0.id == id }! }
    private func lb(_ v: Double) -> Double { toKg(v, .lb) }
    private func gym() -> Profile { var p = Profile(); p.equipment = Equipment.allCases; p.experience = .intermediate; return p }
    @MainActor private func model() -> AppModel {
        let m = AppModel(storage: Storage(root: FileManager.default.temporaryDirectory.appendingPathComponent("review-" + uid())))
        m.saveProfile(gym()); return m
    }
    private func run(_ body: @MainActor () throws -> Void) rethrows { try MainActor.assumeIsolated { try body() } }

    // MARK: Loads

    /// On an assisted machine the number is help, so a lighter number is a harder set.
    func testAssistedMachinesGetNoWarmupHarderThanTheWork() {
        for id in ["assisted-dip", "assisted-pull-up"] {
            XCTAssertEqual(Coach.warmupSets(workingKg: lb(100), exercise: exercise(id), profile: gym()), [], id)
        }
    }
    func testAddedWarmupOnAnAssistedMachineHasMoreHelp() { run {
        let m = model(); m.startEmpty()
        let entry = m.addToWorkout([exercise("assisted-dip")])[0]
        for set in m.active!.exercises[0].sets { m.updateSet(entry, set.id) { $0.weightKg = self.lb(100) } }
        m.addWarmup(entry)
        XCTAssertGreaterThan(m.active!.exercises[0].sets[0].weightKg, lb(100))
    } }
    func testAssistanceAndBandsAreNotWeightLifted() {
        let sets = [SetLog(weightKg: 40, reps: 10, done: true)]
        for id in ["assisted-dip", "band-squat"] {
            let s = Session(name: "Day", exercises: [SessionExercise(exerciseId: id, sets: sets)])
            let totals = WorkoutLogic.totals(s) { self.exercise($0) }
            XCTAssertEqual(totals.volumeKg, 0, id); XCTAssertEqual(totals.sets, 1, id)
        }
    }
    func testChangingUnitsMovesTheUsualBarAndPlate() {
        var p = gym()
        p.setUnit(.kg)
        XCTAssertEqual(p.barKg, 20, accuracy: 0.001); XCTAssertEqual(p.smallestPlateKg, 1.25, accuracy: 0.001)
        p.setUnit(.lb)
        XCTAssertEqual(p.barKg, lb(45), accuracy: 0.001); XCTAssertEqual(p.smallestPlateKg, lb(2.5), accuracy: 0.001)
        p.barKg = lb(35); p.setUnit(.kg)
        XCTAssertEqual(p.barKg, lb(35), accuracy: 0.001, "a bar you chose is still the same bar")
    }
    func testChangingUnitsReachesEveryPlace() {
        var p = gym(); let id = p.addPlace()!.id
        p.setUnit(.kg); p.selectPlace(id)
        XCTAssertEqual(p.barKg, 20, accuracy: 0.001); XCTAssertEqual(p.smallestPlateKg, 1.25, accuracy: 0.001)
    }
    func testOneRepMaxOnlyWhereItMeansSomething() {
        XCTAssertTrue(Coach.hasOneRepMax(exercise("barbell-back-squat")))
        for id in ["assisted-pull-up", "assisted-dip", "push-up", "wall-sit", "treadmill-run"] { XCTAssertFalse(Coach.hasOneRepMax(exercise(id)), id) }
    }
    func testOldDataReadBackAtLaunchDoesNotReplaceNewer() {
        let old = WatchPayload(profile: gym(), routines: [], customExercises: [], sessions: [], sentAt: 100 * dayMs)
        XCTAssertFalse(old.replaces(dataSentAt: 120 * dayMs, stored: true))
        XCTAssertTrue(old.replaces(dataSentAt: 120 * dayMs, stored: false), "delivered now: the iPhone's clock was set back")
        XCTAssertTrue(old.replaces(dataSentAt: 99 * dayMs, stored: true))
    }

    // MARK: Swapping

    func testSwappingAfterAPainFlagKeepsTheFlag() { run {
        let m = model(); m.startEmpty()
        let entry = m.addToWorkout([exercise("barbell-back-squat")])[0]
        m.updateSet(entry, m.active!.exercises[0].sets[0].id) { $0.pain = true }
        m.swapExercise(entry, for: exercise("leg-press"))
        XCTAssertEqual(m.active!.exercises.map(\.exerciseId), ["barbell-back-squat", "leg-press"])
        XCTAssertEqual(m.active!.exercises[0].sets.map(\.pain), [true])
        let new = m.active!.exercises[1]
        for set in new.sets { m.logSet(new.id, set.id, weightKg: 80, reps: 8) }
        XCTAssertNil(WorkoutLogic.nextUp(m.active!), "no going back to the exercise that hurt")
        let done = m.finishWorkout()!
        XCTAssertEqual(done.exercises.map(\.exerciseId), ["barbell-back-squat", "leg-press"], "the flag reaches history")
        XCTAssertEqual(try! m.repeatSession(done.id).exercises.map(\.exerciseId), ["leg-press"])
    } }
    func testSwappingPartWayKeepsTheSetCount() { run {
        let m = model(); m.startEmpty()
        let entry = m.addToWorkout([exercise("barbell-back-squat")])[0]
        m.logSet(entry, m.active!.exercises[0].sets[0].id, weightKg: 60, reps: 8)
        m.swapExercise(entry, for: exercise("leg-press"))
        let new = m.active!.exercises[1]
        XCTAssertEqual(new.sets.count, 2); XCTAssertEqual(new.target?.sets, 2)
        for set in new.sets { m.logSet(new.id, set.id, weightKg: 80, reps: 8) }
        let done = m.finishWorkout()!
        let again = try! m.repeatSession(done.id)
        XCTAssertEqual(again.exercises.map { $0.sets.filter { $0.type != .warmup }.count }, [1, 2], "three sets, as trained")
    } }
    private func worked(_ s: Session) -> [Int] { s.exercises.map { $0.sets.filter { $0.type != .warmup }.count } }
    /// Squat once, then two swaps before anything else is logged.
    func testSwappingTwiceStillKeepsTheSetCount() { run {
        let m = model(); m.startEmpty()
        let entry = m.addToWorkout([exercise("barbell-back-squat")])[0]
        m.logSet(entry, m.active!.exercises[0].sets[0].id, weightKg: 60, reps: 8)
        let second = m.swapExercise(entry, for: exercise("leg-press"))
        m.swapExercise(second, for: exercise("hack-squat"))
        let new = m.active!.exercises[1]
        XCTAssertEqual(new.substitutedFrom, "barbell-back-squat")
        for set in new.sets { m.logSet(new.id, set.id, weightKg: 80, reps: 8) }
        XCTAssertEqual(worked(try! m.repeatSession(m.finishWorkout()!.id)), [1, 2])
    } }
    func testAReplacementMovedLaterStillSharesTheSetCount() { run {
        let m = model(); m.startEmpty()
        let entry = m.addToWorkout([exercise("barbell-back-squat"), exercise("lying-leg-curl")])[0]
        m.logSet(entry, m.active!.exercises[0].sets[0].id, weightKg: 60, reps: 8)
        m.swapExercise(entry, for: exercise("leg-press"))
        m.moveInWorkout(from: IndexSet(integer: 1), to: 3)
        for e in m.active!.exercises { for set in e.sets where !set.done { m.logSet(e.id, set.id, weightKg: 40, reps: 8) } }
        XCTAssertEqual(worked(try! m.repeatSession(m.finishWorkout()!.id)), [1, 3, 2])
    } }
    /// Flagging the last set left must not send the screen to another exercise; only a swap leaves one behind.
    func testAPainFlagAloneDoesNotMoveOn() { run {
        let m = model(); m.startEmpty()
        let entry = m.addToWorkout([exercise("barbell-back-squat"), exercise("leg-press")])[0]
        for set in m.active!.exercises[0].sets.dropLast() { m.logSet(entry, set.id, weightKg: 60, reps: 8) }
        m.updateSet(entry, m.active!.exercises[0].sets.last!.id) { $0.pain = true }
        XCTAssertEqual(WorkoutLogic.nextUp(m.active!)?.id, entry)
    } }
    func testUndoLeavesAWeightChangedSince() { run {
        let m = model(); m.startEmpty()
        let entry = m.addToWorkout([exercise("leg-press")])[0]
        let sets = m.active!.exercises[0].sets
        let logged = m.logSet(entry, sets[0].id, weightKg: 100, reps: 8)!
        m.updateSet(entry, sets[1].id) { $0.weightKg = 120 }
        m.undo(logged)
        XCTAssertEqual(m.active!.exercises[0].sets[1].weightKg, 120, "changed by hand")
        XCTAssertEqual(m.active!.exercises[0].sets[2].weightKg, sets[2].weightKg, "carried, so it goes back")
    } }

    // MARK: Dates, pace and files

    func testWeekStartsAtTheStartOfMondayWhenClocksSkipMidnight() {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/Santiago")!
        // Sunday 2025-09-07 has no 00:00 in Santiago.
        let sunday = c.date(from: DateComponents(year: 2025, month: 9, day: 7, hour: 12))!.ms
        let monday = c.date(from: DateComponents(year: 2025, month: 9, day: 1))!.ms
        XCTAssertEqual(weekStart(sunday, calendar: c), monday)
    }
    func testPaceIgnoresSetsWithNoTime() {
        let run = exercise("treadmill-run")
        let sets = [SetLog(weightKg: 0, reps: 1200, done: true, distanceM: 3000), SetLog(weightKg: 0, reps: 0, done: true, distanceM: 2000)]
        let s = Session(name: "Run", endedAt: 1, exercises: [SessionExercise(exerciseId: run.id, sets: sets)])
        let rows = SessionComparison.compare(s, sessions: [], exercise: { _ in run })[0].rows(.kg)
        XCTAssertEqual(rows.first { $0.label == "Average pace" }?.value, Cardio.paceText(seconds: 1200, meters: 3000, run, .kg))
    }
    func testAHugeDurationInAFileDoesNotCrash() {
        XCTAssertEqual(WorkoutImport.durationSeconds("999999999999999999:00"), 172_800)
        XCTAssertEqual(WorkoutImport.durationSeconds("1:05:00"), 3900)
    }
}
