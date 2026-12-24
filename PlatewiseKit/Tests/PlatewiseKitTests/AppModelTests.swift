import XCTest
@testable import PlatewiseKit

/// XCTest on Linux cannot discover @MainActor classes, so each test steps onto the main actor itself.
final class AppModelTests: XCTestCase {
    @MainActor private func folder() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent("pw-" + uid()) }
    @MainActor private func ready(_ url: URL, source: String? = nil) -> AppModel {
        let m = AppModel(storage: Storage(root: url), source: source)
        var p = Profile(); p.equipment = Equipment.allCases; m.saveProfile(p); return m
    }
    @MainActor private func ex(_ m: AppModel, _ ids: String...) -> [Exercise] { ids.compactMap { m.exercise($0) } }
    /// Logs every open set at a weight (warm-ups as they are).
    @MainActor private func logAll(_ m: AppModel, kg: Double, reps: Int) {
        var guardCount = 0
        while let s = m.active, let e = WorkoutLogic.nextUp(s), let x = WorkoutLogic.currentSet(e), guardCount < 200 { m.logSet(e.id, x.id, weightKg: x.type == .warmup ? x.weightKg : kg, reps: reps); guardCount += 1 }
    }

    func testLibraryLoads() { MainActor.assumeIsolated { XCTAssertEqual(Library.builtIn.count, 188); XCTAssertEqual(Set(Library.builtIn.map(\.id)).count, 188) } }

    func testRoutineToSecondWorkoutSuggestion() throws { try MainActor.assumeIsolated {
        let m = ready(folder()); let r = m.createRoutine()
        XCTAssertEqual(m.profile?.activeRoutineId, r.id)
        m.addExercises(ex(m, "barbell-back-squat", "barbell-bench-press", "dumbbell-curl"), routineId: r.id, dayId: r.days[0].id)
        XCTAssertEqual(m.routine(r.id)?.days[0].exercises.map(\.repHi), [8, 8, 15])
        let s = try m.startWorkout(routineId: r.id, dayId: r.days[0].id)
        XCTAssertEqual(s.name, "My routine"); XCTAssertNil(s.exercises[0].prescription?.weightKg); XCTAssertEqual(s.exercises[0].sets.count, 3)
        XCTAssertEqual(try m.startWorkout(routineId: r.id, dayId: r.days[0].id).id, s.id, "a second start returns the same workout")
        logAll(m, kg: toKg(135, .lb), reps: 8)
        let done = try XCTUnwrap(m.finishWorkout(fatigue: 2, note: "  ok "))
        XCTAssertEqual(done.note, "ok"); XCTAssertNil(m.active); XCTAssertEqual(m.sessions.count, 1); XCTAssertNil(m.rest)
        let next = try m.startWorkout(routineId: r.id, dayId: r.days[0].id)
        let squat = next.exercises[0]
        XCTAssertEqual(fromKg(squat.prescription?.weightKg ?? 0, .lb), 140); XCTAssertEqual(squat.prescription?.decision, .addWeight)
        XCTAssertTrue(squat.sets.contains { $0.type == .warmup })
        XCTAssertEqual(m.previousSet(squat, squat.sets.first { $0.type == .working }!)?.reps, 8)
    } }
    func testLogUndoAndCarry() throws { try MainActor.assumeIsolated {
        let m = ready(folder()); m.startEmpty(); let id = m.addToWorkout(ex(m, "barbell-bench-press"))[0]
        let sets = m.active!.exercises[0].sets
        let l = try XCTUnwrap(m.logSet(id, sets[0].id, weightKg: 60, reps: 7, rir: 1))
        XCTAssertNil(m.logSet(id, sets[0].id, weightKg: 60, reps: 7), "a double tap logs once")
        XCTAssertEqual(m.active!.exercises[0].sets.map(\.weightKg), [60, 60, 60]); XCTAssertEqual(m.rest?.total, 150)
        m.undo(l)
        XCTAssertEqual(m.active!.exercises[0].sets, sets); XCTAssertNil(m.rest)
    } }
    func testSupersetAlternatesAndRestsAfterTheRound() throws { try MainActor.assumeIsolated {
        let m = ready(folder()); let r = m.createRoutine(); let d = r.days[0].id
        m.addExercises(ex(m, "dumbbell-curl", "triceps-pushdown"), routineId: r.id, dayId: d)
        m.updateRoutine(r.id) { RoutineLogic.setLink(&$0.days[0].exercises, 0, on: true) }
        try m.startWorkout(routineId: r.id, dayId: d)
        var order: [String] = [], rests: [Int] = []
        for _ in 0..<6 { let e = WorkoutLogic.nextUp(m.active!)!; order.append(e.exerciseId); rests.append(m.logSet(e.id, WorkoutLogic.currentSet(e)!.id, weightKg: 10, reps: 12)!.rest) }
        XCTAssertEqual(order, ["dumbbell-curl", "triceps-pushdown", "dumbbell-curl", "triceps-pushdown", "dumbbell-curl", "triceps-pushdown"]); XCTAssertEqual(rests, [0, 60, 0, 60, 0, 0])
    } }
    func testNothingIsLostOnRelaunch() throws { try MainActor.assumeIsolated {
        let url = folder(); let a = ready(url); a.startEmpty(name: "Legs"); let id = a.addToWorkout(ex(a, "leg-press"))[0]
        a.logSet(id, a.active!.exercises[0].sets[0].id, weightKg: 100, reps: 10)
        let b = AppModel(storage: Storage(root: url))
        XCTAssertEqual(b.active, a.active); XCTAssertEqual(b.rest, a.rest); XCTAssertEqual(b.profile, a.profile); XCTAssertEqual(b.active?.name, "Legs")
    } }
    func testDamagedFileIsKeptAside() throws { try MainActor.assumeIsolated {
        let url = folder(); let a = ready(url); a.createRoutine()
        try Data("{oops".utf8).write(to: url.appendingPathComponent("routines.json"))
        let b = AppModel(storage: Storage(root: url)); XCTAssertEqual(b.routines, []); XCTAssertNotNil(b.profile)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: url.path).contains { $0.hasPrefix("routines.json.unreadable") })
    } }
    func testBackupRoundTripAndRejects() throws { try MainActor.assumeIsolated {
        let m = ready(folder()); let r = m.createRoutine(); m.addExercises(ex(m, "push-up"), routineId: r.id, dayId: r.days[0].id); m.addBodyMetric(80)
        try m.startWorkout(routineId: r.id, dayId: r.days[0].id); logAll(m, kg: 0, reps: 12); m.finishWorkout(); m.startEmpty()
        let data = try m.exportBackup(); let n = AppModel(storage: Storage(root: folder()))
        XCTAssertEqual(try n.importBackup(data), "Restored 1 workout and 1 routine.")
        XCTAssertEqual(n.sessions, m.sessions); XCTAssertEqual(n.routines, m.routines); XCTAssertEqual(n.active, m.active); XCTAssertEqual(n.bodyMetrics, m.bodyMetrics); XCTAssertEqual(n.profile, m.profile)
        for bad in ["", "{}", "{\"app\":\"platewise\",\"version\":9}", "{\"app\":\"platewise\",\"version\":1,\"data\":{}}"] { XCTAssertThrowsError(try n.importBackup(Data(bad.utf8))); XCTAssertEqual(n.sessions, m.sessions) }
    } }
    func testWebBackupOpens() throws { try MainActor.assumeIsolated {
        guard let url = Bundle.module.url(forResource: "web-backup", withExtension: "json", subdirectory: "Goldens") else { throw XCTSkip("no web backup yet") }
        let m = AppModel(storage: Storage(root: folder())); let text = try m.importBackup(Data(contentsOf: url))
        XCTAssertTrue(text.hasPrefix("Restored")); XCTAssertGreaterThan(m.sessions.count, 0)
        XCTAssertFalse(m.sessions.flatMap(\.exercises).contains { m.exercise($0.exerciseId) == nil })
    } }
    func testWatchRoundTrip() throws { try MainActor.assumeIsolated {
        let phone = ready(folder()); let r = phone.createRoutine(); phone.addExercises(ex(phone, "goblet-squat"), routineId: r.id, dayId: r.days[0].id)
        let watch = AppModel(storage: Storage(root: folder()), source: "watch")
        let wire = try JSONDecoder().decode(WatchPayload.self, from: JSONEncoder().encode(phone.watchPayload()!))
        watch.apply(wire, unsent: [])
        try watch.startWorkout(routineId: r.id, dayId: r.days[0].id); logAll(watch, kg: 20, reps: 12)
        let s = try XCTUnwrap(watch.finishWorkout()); XCTAssertEqual(s.source, "watch")
        watch.apply(phone.watchPayload()!, unsent: [s.id]); XCTAssertEqual(watch.sessions.map(\.id), [s.id], "an unsent workout survives a sync")
        XCTAssertTrue(phone.receive(s)); XCTAssertFalse(phone.receive(s)); XCTAssertEqual(phone.sessions.count, 1)
        watch.apply(phone.watchPayload()!, unsent: []); XCTAssertEqual(watch.sessions.count, 1)
    } }
    func testSwapKeepsLoggedSets() { MainActor.assumeIsolated {
        let m = ready(folder()); m.startEmpty(); let id = m.addToWorkout(ex(m, "barbell-bench-press"))[0]
        m.logSet(id, m.active!.exercises[0].sets[0].id, weightKg: 60, reps: 8)
        let new = m.swapExercise(id, for: m.exercise("dumbbell-bench-press")!)
        XCTAssertEqual(m.active!.exercises.map { $0.sets.count }, [1, 2]); XCTAssertEqual(m.active!.exercises[1].id, new); XCTAssertEqual(m.active!.exercises[1].substitutedFrom, "barbell-bench-press")
    } }
    func testReferralBlocksOnlyReadyMade() throws { try MainActor.assumeIsolated {
        let m = ready(folder()); var r = m.createRoutine(); m.addExercises(ex(m, "push-up"), routineId: r.id, dayId: r.days[0].id); m.updateProfile { $0.screening.symptoms = true }
        XCTAssertNil(try m.startWorkout(routineId: r.id, dayId: r.days[0].id).exercises[0].prescription); m.discardWorkout(); XCTAssertNil(m.active)
        m.updateRoutine(r.id) { $0.coachId = .strength }; r = m.routine(r.id)!
        XCTAssertThrowsError(try m.startWorkout(routineId: r.id, dayId: r.days[0].id)); XCTAssertNil(m.todayRoutine)
    } }
    func testSearch() { MainActor.assumeIsolated {
        let m = ready(folder())
        XCTAssertEqual(m.findExercises("").first?.id, "barbell-back-squat"); XCTAssertTrue(m.findExercises("rdl").prefix(4).contains { $0.id == "barbell-rdl" })
        XCTAssertEqual(m.findExercises("benhc press").first?.name.contains("ench press"), true); XCTAssertTrue(m.findExercises("zzzz").isEmpty)
        m.updateProfile { $0.equipment = [.bodyweight] }; XCTAssertTrue(m.findExercises("").allSatisfy { $0.equipment == [.bodyweight] })
    } }
    func testCSVAndUnits() throws { try MainActor.assumeIsolated {
        let m = ready(folder()); m.startEmpty(name: "=cmd"); let id = m.addToWorkout(ex(m, "barbell-row"))[0]
        m.logSet(id, m.active!.exercises[0].sets[0].id, weightKg: toKg(135, .lb), reps: 8); m.finishWorkout()
        let t = String(decoding: m.exportCSV(), as: UTF8.self); XCTAssertTrue(t.contains("'=cmd")); XCTAssertTrue(t.contains(",135,8,"))
        for v in stride(from: 2.5, through: 600, by: 2.5) { XCTAssertEqual(fromKg(toKg(v, .lb), .lb), v) }
        XCTAssertEqual(platesPerSide(totalKg: toKg(225, .lb), barKg: toKg(45, .lb), unit: .lb).plates, [45, 45]); XCTAssertEqual(numText(108.2), "108.2"); XCTAssertEqual(numText(130.25), "130.25"); XCTAssertEqual(clockText(3725), "1:02:05")
    } }
}
