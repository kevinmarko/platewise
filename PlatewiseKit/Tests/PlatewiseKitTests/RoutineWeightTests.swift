import XCTest
@testable import PlatewiseKit

/// A weight typed into the routine, and how it gives way to what was actually lifted.
final class RoutineWeightTests: XCTestCase {
    @MainActor private func ready() -> AppModel {
        let m = AppModel(storage: Storage(root: FileManager.default.temporaryDirectory.appendingPathComponent("pw-" + uid())))
        var p = Profile(); p.equipment = Equipment.allCases; m.saveProfile(p); return m
    }
    @MainActor private func logAll(_ m: AppModel, kg: Double, reps: Int) {
        var guardCount = 0
        while let s = m.active, let e = WorkoutLogic.nextUp(s), let x = WorkoutLogic.currentSet(e), guardCount < 200 { m.logSet(e.id, x.id, weightKg: x.type == .warmup ? x.weightKg : kg, reps: reps); guardCount += 1 }
    }
    /// A routine holding one bench press with a typed weight.
    @MainActor private func bench(_ m: AppModel, kg: Double?, typedAt: Millis) throws -> Routine {
        let r = m.createRoutine()
        var entry = RoutineLogic.newExercise(try XCTUnwrap(m.exercise("barbell-bench-press")))
        entry.weightKg = kg
        entry.weightSetAt = kg == nil ? nil : typedAt
        m.addEntry(entry, routineId: r.id, dayId: r.days[0].id)
        return try XCTUnwrap(m.routine(r.id))
    }
    private func working(_ e: SessionExercise) -> [Double] { e.sets.filter { $0.type == .working }.map(\.weightKg) }

    func testTypedWeightStartsTheFirstWorkout() throws { try MainActor.assumeIsolated {
        let m = ready(), kg = toKg(135, .lb)
        let r = try bench(m, kg: kg, typedAt: nowMs())
        let s = try m.startWorkout(routineId: r.id, dayId: r.days[0].id)
        XCTAssertEqual(working(s.exercises[0]), [kg, kg, kg])
        XCTAssertEqual(s.exercises[0].prescription?.decision, .start)
        XCTAssertTrue(s.exercises[0].sets.contains { $0.type == .warmup }, "a heavy typed weight is warmed up to like any other")
    } }

    func testWhatWasLiftedTakesOverUntilANewNumberIsTyped() throws { try MainActor.assumeIsolated {
        let m = ready()
        let r = try bench(m, kg: toKg(135, .lb), typedAt: nowMs() - 1000)
        try m.startWorkout(routineId: r.id, dayId: r.days[0].id)
        logAll(m, kg: toKg(145, .lb), reps: 5)
        m.finishWorkout()
        let entry = try XCTUnwrap(m.routine(r.id)?.days[0].exercises.first)
        XCTAssertNil(Coach.typedWeight(entry, sessions: m.sessions))
        XCTAssertEqual(fromKg(m.routineWeight(entry) ?? 0, .lb), 145)

        var retyped = entry
        retyped.weightKg = toKg(95, .lb)
        retyped.weightSetAt = nowMs() + 1000
        XCTAssertEqual(m.prescription(retyped)?.weightKg, toKg(95, .lb))
    } }

    func testAPainFlagComesBeforeATypedWeight() throws { try MainActor.assumeIsolated {
        let m = ready()
        let r = try bench(m, kg: nil, typedAt: 0)
        try m.startWorkout(routineId: r.id, dayId: r.days[0].id)
        let e = m.active!.exercises[0]
        m.logSet(e.id, e.sets[0].id, weightKg: toKg(135, .lb), reps: 8)
        m.updateSet(e.id, e.sets[0].id) { $0.pain = true }
        m.finishWorkout()
        var entry = try XCTUnwrap(m.routine(r.id)?.days[0].exercises.first)
        entry.weightKg = toKg(225, .lb)
        entry.weightSetAt = nowMs() + 1000
        XCTAssertEqual(m.prescription(entry)?.decision, .backOff)
        XCTAssertLessThan(m.prescription(entry)?.weightKg ?? .infinity, toKg(135, .lb))
    } }

    func testTheWeightIsSaved() throws { try MainActor.assumeIsolated {
        let m = ready()
        let r = try bench(m, kg: 60, typedAt: 5)
        let back = try JSONDecoder().decode(Routine.self, from: JSONEncoder().encode(r))
        XCTAssertEqual(back.days[0].exercises[0].weightKg, 60)
        XCTAssertEqual(back.days[0].exercises[0].weightSetAt, 5)
    } }

    func testTheRepEndTypedLastWins() {
        var e = RoutineExercise(exerciseId: "x", sets: 3, repLo: 12, repHi: 8, rir: 2, restSec: 60)
        RoutineLogic.orderReps(&e, keepingFewest: true)
        XCTAssertEqual([e.repLo, e.repHi], [12, 12])
        e.repHi = 5
        RoutineLogic.orderReps(&e, keepingFewest: false)
        XCTAssertEqual([e.repLo, e.repHi], [5, 5])
    }
}
