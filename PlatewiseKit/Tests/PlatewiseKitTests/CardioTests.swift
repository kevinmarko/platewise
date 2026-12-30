import XCTest
@testable import PlatewiseKit

final class CardioTests: XCTestCase {
    private let lib = Library.builtIn
    private let mile = 1609.344
    private func ex(_ id: String) -> Exercise { lib.first { $0.id == id }! }
    private func byId(_ id: String) -> Exercise? { lib.first { $0.id == id } }
    private func done(_ seconds: Int, _ meters: Double? = nil, pain: Bool? = nil) -> SetLog { SetLog(weightKg: 0, reps: seconds, pain: pain, done: true, distanceM: meters) }
    private func workout(_ id: String, day: Double, _ entries: [SessionExercise]) -> Session {
        Session(id: id, name: "W", startedAt: day * dayMs, endedAt: day * dayMs + 45 * 60_000, exercises: entries)
    }
    private func run(_ id: String, day: Double, _ sets: SetLog...) -> Session { workout(id, day: day, [SessionExercise(exerciseId: "treadmill-run", sets: sets)]) }
    private func lift(_ sets: Int = 3) -> SessionExercise {
        SessionExercise(exerciseId: "barbell-back-squat", sets: (0..<sets).map { _ in SetLog(weightKg: 100, reps: 5, rir: 2, done: true) })
    }
    private let custom = Exercise(id: "c1", name: "Prowler intervals", pattern: .carry, primary: [], equipment: [.bodyweight], loading: .bodyweight, measure: .seconds, compound: false, custom: true, cardio: true)

    @MainActor private func model(_ url: URL = FileManager.default.temporaryDirectory.appendingPathComponent("cardio-" + uid())) -> AppModel {
        let m = AppModel(storage: Storage(root: url))
        var p = Profile(); p.equipment = Equipment.allCases; p.unit = .lb; m.saveProfile(p); return m
    }
    /// An empty workout with these exercises.
    @MainActor private func started(_ ids: String..., in m: AppModel? = nil) -> AppModel {
        let m = m ?? model()
        m.startEmpty(); m.addToWorkout(ids.compactMap { m.exercise($0) }); return m
    }

    // MARK: Saved data

    func testOldDataLoadsAndOldReadersSurvive() throws {
        let old = try JSONDecoder().decode(SetLog.self, from: Data(#"{"id":"a","type":"working","weightKg":60,"reps":8,"done":true}"#.utf8))
        XCTAssertNil(old.distanceM)
        // What an older version knows: the same fields without the two new ones, and only these measures.
        struct OldSet: Decodable { let id: String, type: String, weightKg: Double, reps: Int, done: Bool }
        enum OldMeasure: String, Decodable { case reps, seconds }
        struct OldExercise: Decodable { let id: String, name: String, pattern: PlatewiseKit.Pattern, loading: Loading, measure: OldMeasure, primary: [Muscle] }
        let set = try JSONDecoder().decode(OldSet.self, from: JSONEncoder().encode(done(1800, 5000)))
        XCTAssertEqual(set.reps, 1800); XCTAssertEqual(set.weightKg, 0)
        let oldCustom = try JSONDecoder().decode(OldExercise.self, from: JSONEncoder().encode(custom))
        XCTAssertEqual(oldCustom.measure, .seconds); XCTAssertEqual(oldCustom.primary, [])
        XCTAssertEqual(try JSONDecoder().decode(Exercise.self, from: JSONEncoder().encode(custom)), custom)
        // Strength data is written exactly as before.
        let plain = String(decoding: try JSONEncoder().encode(SetLog(weightKg: 60, reps: 8)), as: UTF8.self)
        XCTAssertFalse(plain.contains("distanceM"))
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(ex("plank")), as: UTF8.self).contains("cardio"))
    }

    func testDistancesThatCannotBeAreDropped() throws {
        for bad in [0, -5, Double.nan, .infinity, 2_000_000] { XCTAssertNil(SetLog(weightKg: 0, reps: 60, distanceM: bad).distanceM) }
        let read = try JSONDecoder().decode(SetLog.self, from: Data(#"{"id":"a","type":"working","weightKg":0,"reps":60,"done":true,"distanceM":-3}"#.utf8))
        XCTAssertNil(read.distanceM)
    }

    func testBuiltInCardio() {
        let all = lib.filter(\.isCardio)
        XCTAssertEqual(all.count, 12)
        for e in all {
            XCTAssertEqual(e.measure, .seconds, e.id); XCTAssertEqual(e.loading, .bodyweight, e.id); XCTAssertFalse(e.compound, e.id)
            XCTAssertNotEqual(Cardio.kind(e), .other, e.id)
            XCTAssertEqual(HowToLibrary.guide(for: e.id)?.ongoing, true, e.id)
        }
        for e in lib where !e.isCardio { XCTAssertNil(Cardio.kind(named: e.name), e.name) }
        let guide = HowToWalkthrough(guide: HowToLibrary.guide(for: "treadmill-run")!, template: nil)
        XCTAssertTrue(guide.chapters.contains { $0.title == "Keep going" }); XCTAssertFalse(guide.chapters.contains { $0.title == "Hold" })
    }

    func testKinds() {
        let want: [(String, CardioKind?)] = [
            ("Morning jog", .run), ("Treadmill", .run), ("Incline Walk", .walk), ("Hiking", .walk), ("Spinning", .bike), ("Bike sprints", .bike), ("Row erg", .row),
            ("SkiErg", .ski), ("Cross trainer", .elliptical), ("Stairmaster", .stairs), ("Skipping", .jumpRope),
            ("Walking lunge", nil), ("Barbell row", nil), ("Seated cable row", nil), ("Farmer walk", nil), ("Band lateral walk", nil), ("Bench press", nil), ("Crunch", nil), ("Bicycle crunch", nil),
        ]
        for (name, kind) in want { XCTAssertEqual(Cardio.kind(named: name), kind, name) }
        XCTAssertEqual(Cardio.kind(custom), .other)
    }

    // MARK: Units, pace and words

    func testUnitsAndPace() {
        let r = ex("treadmill-run"), bike = ex("stationary-bike"), row = ex("rowing-machine")
        XCTAssertEqual(Cardio.setText(seconds: 1800, meters: 3.1 * mile, r, .lb, pace: true), "30:00, 3.1 mi, 9:41 /mi")
        XCTAssertEqual(Cardio.setText(seconds: 1800, meters: 5000, r, .kg, pace: true), "30:00, 5 km, 6:00 /km")
        XCTAssertEqual(Cardio.setText(seconds: 480, meters: 2000, row, .lb, pace: true), "8:00, 2000 m, 2:00 /500 m")
        XCTAssertEqual(Cardio.paceText(seconds: 3600, meters: 15 * mile, bike, .lb), "15 mph")
        XCTAssertEqual(Cardio.paceText(seconds: 1800, meters: 12_250, bike, .kg), "24.5 km/h")
        XCTAssertNil(Cardio.paceText(seconds: 1800, meters: nil, r, .lb)); XCTAssertNil(Cardio.paceText(seconds: 0, meters: 5000, r, .lb))
        XCTAssertEqual(Cardio.setText(seconds: 1800, meters: nil, r, .lb, pace: true), "30:00")
        XCTAssertEqual(Cardio.setText(seconds: 0, meters: 5000, r, .kg, pace: true), "5 km")
        XCTAssertEqual(Cardio.spoken(seconds: 1800, meters: 5000, r, .kg), "30 minutes, 5 kilometers, 6 minutes per kilometer")
        XCTAssertFalse(Cardio.hasDistance(ex("jump-rope"))); XCTAssertFalse(Cardio.hasDistance(ex("stair-climber"))); XCTAssertTrue(Cardio.hasDistance(custom))
    }

    func testTargetsAndTyping() {
        XCTAssertEqual(Cardio.targetText(1200, 1200), "20 min"); XCTAssertEqual(Cardio.targetText(1200, 1800), "20 to 30 min")
        XCTAssertEqual(Cardio.targetText(90, 90), "1 min 30 s"); XCTAssertEqual(Cardio.targetText(30, 60), "30 s to 1 min")
        let typed: [(String, Int?)] = [("25", 1500), ("25:30", 1530), ("25.30", 1530), ("25,5", 1505), ("25.", 1500), ("1:05:00", 3900), ("0:45", 45), ("", nil), ("25:75", nil), ("a", nil), ("1:2:3:4", nil)]
        for (text, want) in typed { XCTAssertEqual(Cardio.seconds(typed: text), want, text) }
        XCTAssertEqual(Cardio.nudge(1200, by: 1), 1260); XCTAssertEqual(Cardio.nudge(1200, by: -1), 1140)
        XCTAssertEqual(Cardio.nudge(1230, by: 1), 1260); XCTAssertEqual(Cardio.nudge(1230, by: -1), 1200)
        XCTAssertEqual(Cardio.nudge(60, by: 1), 75); XCTAssertEqual(Cardio.nudge(180, by: -1), 165); XCTAssertEqual(Cardio.nudge(3600, by: 1), 3900)
        XCTAssertEqual(Cardio.nudge(3600, by: -1), 3540); XCTAssertEqual(Cardio.nudge(5, by: -1), 0); XCTAssertEqual(Cardio.nudge(Cardio.maxSeconds, by: 3), Cardio.maxSeconds)
    }

    func testSavedTextFollowsTheUnit() {
        XCTAssertEqual(Cardio.inUnit("Farthest run yet: 3.1 mi, up from 2 mi.", .kg), "Farthest run yet: 4.99 km, up from 3.22 km.")
        XCTAssertEqual(Cardio.inUnit("Farthest: 5 km", .kg), "Farthest: 5 km"); XCTAssertEqual(Cardio.inUnit("20 min and 5 mixed", .kg), "20 min and 5 mixed")
    }

    // MARK: Strength numbers stay clean

    func testCardioDoesNotTouchStrengthNumbers() {
        let now = 20 * dayMs, p = Profile()
        let plain = [workout("a", day: 18, [lift()])]
        let mixed = [workout("a", day: 18, [lift(), SessionExercise(exerciseId: "treadmill-run", sets: [done(1800, 5000), done(600)])]), run("b", day: 19, done(3600, 10_000))]
        XCTAssertEqual(Coach.weeklyVolume(sessions: plain, library: lib, profile: p, weekStart: 14 * dayMs), Coach.weeklyVolume(sessions: mixed, library: lib, profile: p, weekStart: 14 * dayMs))
        XCTAssertEqual(Recovery.estimate(sessions: plain, library: lib, now: now), Recovery.estimate(sessions: mixed, library: lib, now: now))
        XCTAssertEqual(WorkoutLogic.totals(plain[0], exercise: byId).volumeKg, WorkoutLogic.totals(mixed[0], exercise: byId).volumeKg)
        for find in [Coach.personalRecords, Coach.currentBests] as [([Session], [Exercise]) -> [PersonalRecord]] {
            let list = find(mixed, lib)
            XCTAssertEqual(list.filter { $0.exerciseId == "barbell-back-squat" }, find(plain, lib))
            XCTAssertTrue(list.filter { $0.exerciseId == "treadmill-run" }.allSatisfy { $0.kind == .reps || $0.kind == .distance })
        }
        // A weight on a cardio set, say from an old import, moves nothing either.
        let odd = workout("c", day: 18, [SessionExercise(exerciseId: "treadmill-run", sets: [SetLog(weightKg: 50, reps: 600, done: true)])])
        XCTAssertEqual(WorkoutLogic.totals(odd, exercise: byId).volumeKg, 0)
        let day = RoutineDay(name: "A", exercises: [RoutineLogic.newExercise(ex("treadmill-run")), RoutineLogic.newExercise(ex("rowing-machine"))])
        let routine = Routine(name: "R", goal: .general, days: [day])
        XCTAssertTrue(RoutineLogic.plannedSets(routine, exercise: byId).isEmpty)
        XCTAssertEqual(Coach.checkRoutine(routine, library: lib).count, 0)
    }

    func testRecordsAreLongestAndFarthest() {
        let events = Coach.personalRecords([run("a", day: 1, done(1200, 3000)), run("b", day: 2, done(1500, 2500)), run("c", day: 3, done(900, 4000))], library: lib)
        func values(_ k: PersonalRecord.Kind) -> [Double] { events.filter { $0.kind == k }.map(\.value) }
        XCTAssertEqual(values(.reps).max(), 1500); XCTAssertEqual(values(.distance).max(), 4000); XCTAssertEqual(values(.weight), []); XCTAssertEqual(values(.e1rm), [])
    }

    func testMadeRoutinesAndDeloads() throws {
        var p = Profile(); p.equipment = Equipment.allCases; p.screeningAt = nowMs(); p.daysPerWeek = 4
        let ids = try Coach.buildPlan(profile: p, library: lib, now: nowMs()).days.flatMap(\.exercises).map(\.exerciseId)
        XCTAssertFalse(ids.contains { ex($0).isCardio })
        // Twelve weeks of nothing but runs are not twelve hard weeks of lifting.
        let runs = (0..<36).map { run("r\($0)", day: 100 + Double($0) * 7 / 3, done(1800)) }
        XCTAssertFalse(Coach.checkDeload(sessions: runs.reversed(), library: lib, profile: p, now: 185 * dayMs).due)
    }

    // MARK: Next time

    func testTimeToAimFor() {
        let r = ex("treadmill-run")
        let re = RoutineExercise(exerciseId: r.id, sets: 1, repLo: 1200, repHi: 1800, rir: 3, restSec: 60)
        func next(_ s: [Session], _ now: Double, _ edit: (inout Profile) -> Void = { _ in }) -> Prescription {
            var p = Profile(); edit(&p); return Coach.prescribe(re, exercise: r, sessions: s, profile: p, now: now * dayMs)
        }
        XCTAssertEqual(next([], 1).reps, [1200]); XCTAssertEqual(next([], 1).weightKg, 0); XCTAssertEqual(next([], 1).decision, .start)
        XCTAssertEqual(next([run("a", day: 1, done(1500))], 3).reps, [1500])
        XCTAssertEqual(next([run("a", day: 1, done(1500))], 3).decision, .hold)
        XCTAssertEqual(next([run("a", day: 1, done(3000))], 3).reps, [1800]); XCTAssertEqual(next([run("a", day: 1, done(300))], 3).reps, [1200])
        XCTAssertEqual(next([run("a", day: 1, done(1500, nil, pain: true))], 3).reps, [600])
        XCTAssertEqual(next([run("a", day: 1, done(1500, nil, pain: true))], 3).decision, .backOff)
        XCTAssertEqual(next([run("a", day: 1, done(1500))], 3) { $0.deloadUntil = 9 * dayMs }.reps, [1200])
        XCTAssertEqual(next([run("a", day: 1, done(1500))], 90).reps, [1200])
        XCTAssertEqual(next([run("a", day: 1, done(3000))], 3) { $0.suggestWeights = false }.reps, [3000])
    }
    func testARunLoggedByDistanceAloneIsNotForgotten() {
        let r = ex("treadmill-run")
        let re = RoutineExercise(exerciseId: r.id, sets: 1, repLo: 1200, repHi: 1800, rir: 3, restSec: 60)
        func next(_ s: [Session]) -> Prescription { Coach.prescribe(re, exercise: r, sessions: s, profile: Profile(), now: 3 * dayMs) }
        // Three miles, no time: the iPhone allows that.
        let after = next([run("a", day: 1, done(0, 3 * mile))])
        XCTAssertEqual(after.decision, .hold); XCTAssertEqual(after.reps, [1200])
        XCTAssertFalse(after.reason.contains("first"), after.reason)
        // A set with nothing in it is still nothing, and a timed run still sets the time.
        XCTAssertEqual(next([run("a", day: 1, done(0))]).decision, .start)
        XCTAssertEqual(next([run("b", day: 2, done(0, 3 * mile)), run("a", day: 1, done(1500))]).reps, [1500])
    }

    func testAlternativesStayOnTheirSide() {
        var p = Profile(); p.equipment = Equipment.allCases
        let forRun = Coach.substitutes(for: ex("treadmill-run"), library: lib, profile: p)
        XCTAssertFalse(forRun.isEmpty); XCTAssertTrue(forRun.allSatisfy { $0.exercise.isCardio && $0.exercise.id != "treadmill-run" })
        for id in ["barbell-back-squat", "farmer-carry", "plank"] where byId(id) != nil {
            XCTAssertFalse(Coach.substitutes(for: ex(id), library: lib, profile: p).contains { $0.exercise.isCardio }, id)
        }
    }

    func testReview() {
        let p = Profile(), before = run("a", day: 1, done(1200, 3000))
        func notes(_ s: Session) -> [ReviewNote] { Coach.reviewSession(s, previous: [before], library: lib, profile: p, now: 3 * dayMs) }
        XCTAssertTrue(notes(run("b", day: 2, done(1500, 3000))).contains { $0.kind == .win && $0.text.contains("Longest") && $0.text.contains("25:00") })
        XCTAssertTrue(notes(run("b", day: 2, done(1200, 5000))).contains { $0.kind == .win && $0.text.contains("Farthest") })
        XCTAssertFalse(notes(run("b", day: 2, done(1500, 5000))).contains { $0.kind == .next })
        XCTAssertTrue(notes(run("b", day: 2, done(600, nil, pain: true))).contains { $0.text.contains("starts shorter") })
    }

    // MARK: Search and routines

    func testSearch() {
        let all = Set(lib.filter(\.isCardio).map(\.id))
        XCTAssertEqual(Set(ExerciseSearch.find("cardio", in: lib).map(\.id)), all)
        XCTAssertEqual(Set(ExerciseSearch.find("", in: lib, cardioOnly: true).map(\.id)), all)
        XCTAssertFalse(ExerciseSearch.find("", in: lib, muscle: .quads).contains(where: \.isCardio))
        XCTAssertEqual(ExerciseSearch.find("treadmill", in: lib).prefix(2).map(\.isCardio), [true, true])
    }

    func testDefaultsAndMinutes() { MainActor.assumeIsolated {
        let m = model(), e = RoutineLogic.newExercise(ex("treadmill-run"))
        XCTAssertEqual([e.sets, e.repLo, e.repHi, e.restSec], [1, 1200, 1200, 60])
        XCTAssertGreaterThanOrEqual(m.estimateMinutes([e]), 20); XCTAssertLessThanOrEqual(m.estimateMinutes([e]), 30)
        // Without the library the number is the old one.
        XCTAssertLessThan(Coach.estimateMinutes([e]), 20)
    } }

    func testRoutineText() {
        var a = RoutineLogic.newExercise(ex("treadmill-run")), b = RoutineLogic.newExercise(ex("rowing-machine"))
        a.repHi = 1800; a.note = "Easy"; b.sets = 4; b.repLo = 90; b.repHi = 90
        let text = RoutineText.share(Routine(name: "R", goal: .general, days: [RoutineDay(name: "A", exercises: [a, b])]), library: lib)
        XCTAssertTrue(text.contains("1 x 20-30 min, rest 60 s, note: Easy"), text); XCTAssertTrue(text.contains("4 x 90 s, rest 60 s"), text)
        XCTAssertFalse(text.contains("RIR"))
        func read(_ line: String) -> (String?, Int?, Int?) {
            let p = RoutineText.parse(line, library: lib, owned: nil)
            guard let row = p.exercises.first, let out = RoutineText.entry(row, library: Dictionary(uniqueKeysWithValues: lib.map { ($0.id, $0) })) else { return (nil, nil, nil) }
            return (out.exerciseId, out.repLo, out.repHi)
        }
        let lines: [(String, String, Int, Int)] = [
            ("Treadmill run 20 min", "treadmill-run", 1200, 1200), ("Rowing machine 20-30 min", "rowing-machine", 1200, 1800), ("Stationary bike 25:30", "stationary-bike", 1530, 1530),
            ("Outdoor cycling 90 min", "outdoor-cycling", 5400, 5400), ("Plank 90 min", "plank", 3600, 3600), ("Cardio: 20 min treadmill run", "treadmill-run", 1200, 1200), ("Jump rope 5 x 60 s", "jump-rope", 60, 60),
        ]
        for (line, id, lo, hi) in lines { let r = read(line); XCTAssertEqual(r.0, id, line); XCTAssertEqual(r.1, lo, line); XCTAssertEqual(r.2, hi, line) }
        XCTAssertTrue(RoutineText.parse("Cardio: something easy", library: lib, owned: nil).exercises.isEmpty)
        let draft = RoutineDraft.read("Day: A\nTreadmill run (minutes): 1 x 300 min, rest 60 s", library: lib, owned: nil)
        XCTAssertEqual(draft.exercises.first?.repHi, 5400)
    }

    // MARK: Logging

    func testLoggingAndUndo() throws { try MainActor.assumeIsolated {
        let m = started("treadmill-run"), e = try XCTUnwrap(m.active?.exercises.first)
        XCTAssertEqual(e.sets.count, 1); XCTAssertEqual(e.sets[0].reps, 1200); XCTAssertEqual(e.sets[0].weightKg, 0)
        m.addWarmup(e.id); XCTAssertEqual(m.active?.exercises[0].sets.count, 1, "cardio has no warm-up sets")
        let logged = try XCTUnwrap(m.logSet(e.id, e.sets[0].id, weightKg: 0, reps: 1800, distanceM: 5000))
        XCTAssertEqual(m.active?.exercises[0].sets[0].distanceM, 5000)
        XCTAssertEqual(m.active.flatMap(m.cardioTotals)?.seconds, 1800); XCTAssertEqual(m.active.flatMap(m.cardioTotals)?.meters, 5000)
        XCTAssertTrue(m.undo(logged)); XCTAssertEqual(m.active?.exercises[0].sets[0].done, false)
        m.logSet(e.id, e.sets[0].id, weightKg: 0, reps: 1800, distanceM: 5000)
        let csv = String(decoding: { _ = m.finishWorkout(); return m.exportCSV() }(), as: UTF8.self)
        XCTAssertTrue(csv.contains("Distance (mi)")); XCTAssertTrue(csv.contains(",3.11"), csv)
        XCTAssertNil(m.cardioTotals(workout("x", day: 1, [lift()])))
    } }

    func testSwapStartsAFreshTarget() throws { try MainActor.assumeIsolated {
        let m = started("barbell-back-squat"), e = try XCTUnwrap(m.active?.exercises.first)
        m.logSet(e.id, e.sets[0].id, weightKg: 100, reps: 5)
        let id = m.swapExercise(e.id, for: ex("treadmill-run"))
        let new = try XCTUnwrap(m.active?.exercises.first { $0.id == id })
        XCTAssertEqual(new.exerciseId, "treadmill-run"); XCTAssertEqual(new.sets.filter { !$0.done }.map(\.reps), [1200])
        let back = m.swapExercise(id, for: ex("barbell-back-squat"))
        XCTAssertLessThan(try XCTUnwrap(m.active?.exercises.first { $0.id == back }?.target?.repHi), 60)
    } }

    func testStopwatch() throws { try MainActor.assumeIsolated {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("cardio-" + uid())
        let m = started("treadmill-run", "rowing-machine", in: model(url)), list = try XCTUnwrap(m.active?.exercises)
        let a = list[0].sets[0].id, b = list[1].sets[0].id, t = nowMs()
        XCTAssertNil(m.stopwatch(for: a))
        m.startStopwatch(a, now: t); m.startStopwatch(a, now: t + 5000)
        XCTAssertEqual(m.stopwatch(for: a)?.seconds(at: t + 60_000), 60, "a second press changes nothing")
        m.pauseStopwatch(a, now: t + 60_000)
        XCTAssertEqual(m.stopwatch(for: a)?.isRunning, false); XCTAssertEqual(m.stopwatch(for: a)?.seconds(at: t + 90_000), 60)
        m.startStopwatch(a, now: t + 100_000)
        XCTAssertEqual(m.stopwatch(for: a)?.seconds(at: t + 130_000), 90); XCTAssertNil(m.stopwatch(for: b))
        // It keeps counting while the app is closed.
        let again = AppModel(storage: Storage(root: url))
        XCTAssertEqual(again.stopwatch(for: a)?.seconds(at: t + 130_000), 90)
        XCTAssertEqual(CardioStopwatch(setId: a, startedAt: t).seconds(at: t - 1000), 0, "a clock set back")
        XCTAssertEqual(CardioStopwatch(setId: a, startedAt: 0).seconds(at: t), Cardio.maxSeconds)
        again.logSet(list[0].id, a, weightKg: 0, reps: 90)
        XCTAssertNil(again.stopwatch, "logging ends it")
        again.startStopwatch(b); again.removeFromWorkout(list[1].id); XCTAssertNil(again.stopwatch)
        let last = started("treadmill-run"); last.startStopwatch(last.active!.exercises[0].sets[0].id); last.discardWorkout(); XCTAssertNil(last.stopwatch)
    } }

    func testRestoringABackupStopsTheStopwatch() throws { try MainActor.assumeIsolated {
        let m = started("treadmill-run"); let data = try m.exportBackup()
        m.startStopwatch(m.active!.exercises[0].sets[0].id)
        _ = try m.importBackup(data)
        XCTAssertNil(m.stopwatch)
    } }

    func testShortcutLogsTheStopwatch() throws { try MainActor.assumeIsolated {
        let m = started("treadmill-run"), id = m.active!.exercises[0].sets[0].id
        m.startStopwatch(id, now: nowMs() - 600_000)
        _ = m.logCurrentSetFromShortcut()
        XCTAssertEqual(Double(m.active!.exercises[0].sets[0].reps), 600, accuracy: 2)
    } }

    func testDistanceTravelsBetweenPhoneAndWatch() throws { try MainActor.assumeIsolated {
        let m = started("treadmill-run"), before = m.active!
        m.logSet(before.exercises[0].id, before.exercises[0].sets[0].id, weightKg: 0, reps: 1800, distanceM: 5000)
        let logged = m.active!
        func sync(_ a: Session, _ b: Session) throws -> SetLog {
            var doc = LiveDoc(session: a, rest: nil, restAt: 0)
            let ops = try JSONDecoder().decode([LiveOp].self, from: JSONEncoder().encode(LiveMerge.diff(a, b)))
            LiveMerge.apply(ops, to: &doc); return doc.session.exercises[0].sets[0]
        }
        XCTAssertEqual(try sync(before, logged).distanceM, 5000); XCTAssertTrue(try sync(before, logged).done)
        var edited = logged; edited.exercises[0].sets[0].distanceM = 6000
        XCTAssertEqual(try sync(logged, edited).distanceM, 6000)
        edited.exercises[0].sets[0].distanceM = nil
        XCTAssertNil(try sync(logged, edited).distanceM)
    } }

    // MARK: Afterwards

    func testComparisonAndShareCard() throws {
        let old = run("a", day: 1, done(1800, 5000)), now = workout("b", day: 2, [SessionExercise(exerciseId: "treadmill-run", sets: [done(1500, 5000)])])
        let rows = SessionComparison.compare(now, sessions: [old], exercise: byId)[0].rows(.kg).map { "\($0.label): \($0.text)" }
        XCTAssertEqual(rows, ["Time: 25:00, down 5:00", "Distance: 5 km, same", "Average pace: 5:00 /km, faster"])
        // Pace only counts the sets with a distance.
        let part = run("c", day: 3, done(1500, 5000), done(600))
        XCTAssertTrue(SessionComparison.compare(part, sessions: [], exercise: byId)[0].rows(.kg).contains { $0.value == "5:00 /km" })
        let card = WorkoutShareCard(session: now, sessions: [old, now], library: lib, unit: .kg)
        XCTAssertEqual(card.cardio, "25:00, 5 km")
        XCTAssertNil(WorkoutShareCard(session: workout("d", day: 4, [lift()]), sessions: [], library: lib, unit: .kg).cardio)
    }

    func testWhatKindOfWorkoutItWas() {
        func mostly(_ e: [SessionExercise], planned: Bool = false) -> (kind: CardioKind, outdoor: Bool)? { Cardio.mostly(workout("a", day: 1, e), planned: planned, exercise: byId) }
        let jog = SessionExercise(exerciseId: "outdoor-run", sets: [done(1800)]), row = SessionExercise(exerciseId: "rowing-machine", sets: [done(1800)])
        XCTAssertEqual(mostly([jog])?.kind, .run); XCTAssertEqual(mostly([jog])?.outdoor, true)
        XCTAssertEqual(mostly([jog, row])?.kind, .other); XCTAssertEqual(mostly([jog, row])?.outdoor, false)
        XCTAssertEqual(mostly([row, lift(3)])?.kind, .row); XCTAssertNil(mostly([row, lift(15)])); XCTAssertNil(mostly([lift()])); XCTAssertNil(mostly([]))
        let open = SessionExercise(exerciseId: "outdoor-run", sets: [SetLog(weightKg: 0, reps: 1800)])
        XCTAssertNil(mostly([open])); XCTAssertEqual(mostly([open], planned: true)?.kind, .run)
    }

    // MARK: Import

    func testImport() throws { try MainActor.assumeIsolated {
        let o = WorkoutImport.Options(unit: .lb, dayFirst: false, timeZone: TimeZone(secondsFromGMT: 0)!)
        let strong = """
        Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE
        2020-12-30 18:51:52,Evening,1h,Running (Treadmill),1,0,0,3.1,1800,,,
        2020-12-30 18:51:52,Evening,1h,Paddle Board,1,0,0,2,1200,,,
        2020-12-30 18:51:52,Evening,1h,Farmers Walk Odd,1,50,0,0,40,,,
        """
        let m = model(), f = try WorkoutImport.parse(Data(strong.utf8), options: o), plan = m.planImport(f)
        XCTAssertEqual(plan.names.first { $0.name == "Running (Treadmill)" }?.matched, "treadmill-run")
        XCTAssertEqual(plan.names.first { $0.name == "Paddle Board" }?.newExercise.isCardio, true)
        XCTAssertEqual(plan.names.first { $0.name == "Farmers Walk Odd" }?.newExercise.isCardio, false)
        try m.importWorkouts(plan)
        let set = try XCTUnwrap(m.sessions.first?.exercises.first { $0.exerciseId == "treadmill-run" }?.sets.first)
        XCTAssertEqual(set.reps, 1800); XCTAssertEqual(set.weightKg, 0); XCTAssertEqual(try XCTUnwrap(set.distanceM), 3.1 * mile, accuracy: 0.01)
        let hevy = "title,start_time,end_time,exercise_title,set_type,weight_kg,reps,distance_km,duration_seconds\nA,\"8 Jun 2026, 20:13\",\"8 Jun 2026, 21:22\",Rowing Machine,normal,,,5,1500"
        let h = try WorkoutImport.parse(Data(hevy.utf8), options: o)
        XCTAssertEqual(h.workouts[0].blocks[0].sets[0].meters, 5000); XCTAssertEqual(h.workouts[0].blocks[0].sets[0].seconds, 1500)
    } }

    func testCustomCardio() { MainActor.assumeIsolated {
        let m = model(); m.saveCustomExercise(custom)
        XCTAssertTrue(m.findExercises("", cardioOnly: true).contains { $0.id == "c1" })
        XCTAssertEqual(RoutineLogic.newExercise(custom).repLo, 1200)
        XCTAssertTrue(Coach.weeklyVolume(sessions: [workout("a", day: 1, [SessionExercise(exerciseId: "c1", sets: [done(600)])])], library: lib + [custom], profile: Profile(), weekStart: 0).allSatisfy { $0.sets == 0 })
    } }
}
