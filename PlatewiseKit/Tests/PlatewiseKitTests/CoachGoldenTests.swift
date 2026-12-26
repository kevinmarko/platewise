import Foundation
import XCTest
@testable import PlatewiseKit

/// The Swift rules must give the web engine's answers: text exactly, weights within 1e-6 kg.
final class CoachGoldenTests: XCTestCase {
    func testLibraryResourceMatchesWeb() {
        XCTAssertFalse(Golden.library.isEmpty)
        // Cardio came later and only exists here.
        XCTAssertEqual(Library.builtIn.filter { !$0.isCardio }, Golden.library.filter { $0.custom != true })
    }

    func testPrescribe() throws {
        struct Case: Decodable { let e: String, r: [Int], p: Int, n: Double, s: [Golden.PackedSession], o: Golden.Prescribed }
        struct File: Decodable { let profiles: [Profile], cases: [Case] }
        let file: File = try Golden.load("prescribe")
        XCTAssertGreaterThanOrEqual(file.cases.count, 3000)
        var bad = 0
        for (i, c) in file.cases.enumerated() {
            let ex = try XCTUnwrap(Golden.byId[c.e]), want = c.o.value
            let got = Coach.prescribe(RoutineExercise(exerciseId: c.e, sets: c.r[0], repLo: c.r[1], repHi: c.r[2], rir: c.r[3], restSec: c.r[4]), exercise: ex, sessions: c.s.map(\.session), profile: file.profiles[c.p], now: c.n)
            let same = near(got.weightKg, want.weightKg) && got.reps == want.reps && got.rir == want.rir && got.decision == want.decision && got.reason == want.reason
            if !same { bad += 1; if bad <= 10 { XCTFail("case \(i) \(c.e)\n got \(got)\nwant \(want)") } }
        }
        XCTAssertEqual(bad, 0)
    }

    func testReadyMadeRoutines() throws {
        struct Out: Decodable { let error: String?, id: String?, name: String?, goal: Goal?, coachId: StyleID?, why: [String]?, days: [Golden.PackedDay]? }
        struct Case: Decodable { let p: Profile, lib: Int, o: Out }
        struct File: Decodable { let now: Double, cases: [Case] }
        let file: File = try Golden.load("routines"), all = Golden.library
        let libraries = [all, all.reversed(), all.filter { $0.custom == true }, []]
        XCTAssertGreaterThanOrEqual(file.cases.count, 400)
        for (i, c) in file.cases.enumerated() {
            do {
                let r = try Coach.buildPlan(profile: c.p, library: libraries[c.lib], now: file.now)
                XCTAssertNil(c.o.error, "case \(i) should have thrown")
                XCTAssertEqual(r.id, c.o.id); XCTAssertEqual(r.name, c.o.name); XCTAssertEqual(r.goal, c.o.goal); XCTAssertEqual(r.coachId, c.o.coachId)
                XCTAssertEqual(r.rationale, c.o.why, "case \(i)")
                XCTAssertEqual(r.days.map { Golden.PackedDay($0) }, c.o.days, "case \(i)")
                let ids = r.days.flatMap { [$0.id] + $0.exercises.map(\.id) }
                XCTAssertEqual(Set(ids).count, ids.count)
                for line in [r.name] + r.days.map(\.name) + (r.rationale ?? []) {
                    XCTAssertNil(line.range(of: "coach|plan", options: [.regularExpression, .caseInsensitive]), line)
                }
            } catch let e as CoachError {
                XCTAssertEqual(e == .screeningRefer ? "SCREENING_REFER" : "SCREENING_STALE", c.o.error, "case \(i)")
            }
        }
    }

    func testSmallRules() throws {
        struct Bar: Decodable { let id: String, a: Double, b: Double }
        struct Warm: Decodable { let e: String, p: Int, kg: Double, o: [WarmupSet] }
        struct Max: Decodable { let w: Double, r: Int, o: Double? }
        struct Screen: Decodable { let a: ScreeningAnswers, o: ScreeningResult }
        struct Style: Decodable { let id: StyleID, name: String, role: String, goal: Goal, bestFor: String, approach: String }
        struct File: Decodable { let profiles: [Profile], names: [Exercise], traits: [[String]], bars: [Bar], warmups: [Warm], e1rm: [Max], screening: [Screen], sortedIds: [String], styles: [Style] }
        let f: File = try Golden.load("small")
        let known = Golden.byId.merging(f.names.map { ($0.id, $0) }) { $1 }
        for t in f.traits {
            let e = try XCTUnwrap(known[t[0]])
            let got = [Coach.isAssisted(e), Coach.isBand(e), Coach.isKettlebell(e), Coach.usesOwnBar(e), Coach.isHeavyLift(e), Coach.isBallistic(e), Coach.suitsLightStart(e), Coach.getsWarmup(restSec: 150, exercise: e), Coach.getsWarmup(restSec: 149, exercise: e)]
            XCTAssertEqual(got.map { $0 ? "1" : "0" }.joined(), t[1], e.name)
        }
        for b in f.bars {
            let e = try XCTUnwrap(known[b.id])
            XCTAssertTrue(near(Coach.barFor(e, f.profiles[0]), b.a) && near(Coach.barFor(e, f.profiles[1]), b.b), b.id)
        }
        for w in f.warmups {
            let exercise = try XCTUnwrap(known[w.e])
            let got = Coach.warmupSets(workingKg: w.kg, exercise: exercise, profile: f.profiles[w.p])
            // Deliberately unlike the web app: on an assisted machine a share of the number is more work, not less.
            if Coach.isAssisted(exercise) { XCTAssertEqual(got, [], w.e); continue }
            XCTAssertEqual(got.map(\.reps), w.o.map(\.reps), "\(w.e) \(w.kg)")
            XCTAssertTrue(zip(got, w.o).allSatisfy { near($0.weightKg, $1.weightKg) }, "\(w.e) \(w.kg)")
        }
        for m in f.e1rm { XCTAssertTrue(near(Coach.e1rm(weightKg: m.w, reps: m.r), m.o), "\(m)") }
        for s in f.screening { XCTAssertEqual(Coach.assessScreening(s.a), s.o) }
        XCTAssertEqual(f.sortedIds.reversed().sorted(by: Coach.idLess), f.sortedIds)
        XCTAssertEqual(Coach.styles.count, f.styles.count)
        for s in f.styles { XCTAssertEqual(Coach.style(s.id), TrainingStyle(id: s.id, name: s.name, role: s.role, goal: s.goal, bestFor: s.bestFor, approach: s.approach)) }
        XCTAssertEqual(Coach.styles.map(\.id), f.styles.map(\.id))
    }

    func testSubstitutes() throws {
        struct Case: Decodable { let e: String, p: Int, o: [[String]] }
        struct File: Decodable { let profiles: [Profile], cases: [Case] }
        let f: File = try Golden.load("substitutes")
        for c in f.cases {
            let got = Coach.substitutes(for: try XCTUnwrap(Golden.byId[c.e]), library: Golden.library, profile: f.profiles[c.p])
            XCTAssertEqual(got.map { [$0.exercise.id, $0.why] }, c.o, c.e)
        }
    }

    func testTrainingLogs() throws {
        struct Week: Decodable { let w: Double, o: [MuscleVolume] }
        struct Review: Decodable { let k: Int, at: Double, o: [ReviewNote] }
        struct Log: Decodable { let p: Profile, now: Double, s: [Golden.PackedSession], deload: DeloadAdvice, volume: [Week], records: [PersonalRecord], bests: [PersonalRecord], reviews: [Review] }
        let logs: [Log] = try Golden.load("logs"), lib = Golden.library
        for (i, l) in logs.enumerated() {
            let s = l.s.map(\.session)
            XCTAssertEqual(Coach.checkDeload(sessions: s, library: lib, profile: l.p, now: l.now, calendar: Golden.calendar), l.deload, "log \(i)")
            for (k, w) in l.volume.enumerated() {
                XCTAssertEqual(weekStart(l.now - [0, 7, 21][k] * dayMs, calendar: Golden.calendar), w.w)
                XCTAssertEqual(Coach.weeklyVolume(sessions: s, library: lib, profile: l.p, weekStart: w.w, calendar: Golden.calendar), w.o, "log \(i)")
            }
            same(Coach.personalRecords(s, library: lib), l.records, "records \(i)")
            same(Coach.currentBests(s, library: lib), l.bests, "bests \(i)")
            for r in l.reviews { XCTAssertEqual(Coach.reviewSession(s[r.k], previous: Array(s.dropFirst(r.k + 1)), library: lib, profile: l.p, now: r.at), r.o, "log \(i) review \(r.k)") }
        }
    }
    private func same(_ a: [PersonalRecord], _ b: [PersonalRecord], _ what: String) {
        XCTAssertEqual(a.count, b.count, what)
        for (x, y) in zip(a, b) {
            var z = x
            XCTAssertTrue(near(x.value, y.value) && near(x.weightKg, y.weightKg), what)
            z.value = y.value; z.weightKg = y.weightKg
            XCTAssertEqual(z, y, what)
        }
    }

    func testRoutineEditorHelpers() throws {
        struct Case: Decodable { let days: [Golden.PackedDay], minutes: [Int], hints: [RoutineHint] }
        for (i, c) in try Golden.load("editor", as: [Case].self).enumerated() {
            let days = c.days.map { $0.day() }
            XCTAssertEqual(days.map { Coach.estimateMinutes($0.exercises) }, c.minutes, "case \(i)")
            XCTAssertEqual(Coach.checkRoutine(Routine(name: "R", goal: .general, days: days), library: Golden.library), c.hints, "case \(i)")
        }
    }

    /// Data no web file would hold, but a damaged import might. Nothing here may crash or hang.
    func testOddInputIsSafe() {
        var p = Profile()
        p.smallestPlateKg = 500; p.daysPerWeek = 9; p.sessionMinutes = 0; p.equipment = Equipment.allCases
        XCTAssertNoThrow(try Coach.buildPlan(profile: { var q = p; q.screeningAt = 1; return q }(), library: Golden.library, now: 2))
        let ex = Exercise(id: "x", name: "", pattern: .squat, primary: [], equipment: [], loading: .barbell, compound: true)
        for kg in [-50, 0, 1e-9, 0.3, 1e15, 1e200] {
            let sets = [SetLog(weightKg: kg, reps: 1_000_000, rir: -5, done: true)]
            let s = Session(name: "", startedAt: -1e15, endedAt: 1, exercises: [SessionExercise(exerciseId: "x", sets: sets)])
            var q = p; q.barKg = 0
            _ = Coach.prescribe(RoutineExercise(exerciseId: "x", sets: 0, repLo: 0, repHi: -3, rir: 0, restSec: 0), exercise: ex, sessions: [s], profile: q, now: 0)
            _ = Coach.reviewSession(s, previous: [s], library: [ex], profile: q, now: 0)
        }
        XCTAssertEqual(Coach.estimateMinutes([]), 0)
    }

    func testRecordsAreFast() {
        let lib = Golden.library
        var sessions: [Session] = []
        for i in 0..<500 {
            var list: [SessionExercise] = []
            for k in 0..<7 {
                let sets: [SetLog] = (0..<4).map { n in SetLog(id: "", weightKg: Double(90 - i / 10 + n), reps: 8, done: true) }
                list.append(SessionExercise(exerciseId: lib[(i * 3 + k) % lib.count].id, sets: sets))
            }
            sessions.append(Session(name: "Day", startedAt: Double(500 - i) * dayMs, endedAt: 1, exercises: list))
        }
        var best = Double.infinity
        for _ in 0..<3 {
            let start = Date()
            XCTAssertFalse(Coach.personalRecords(sessions, library: lib).isEmpty)
            best = min(best, Date().timeIntervalSince(start) * 1000)
        }
        print("personalRecords over 500 sessions: \(best) ms")
        XCTAssertLessThan(best, 1000) // debug builds are slow; release takes a few ms
    }
}
