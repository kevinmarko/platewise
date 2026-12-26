import XCTest
@testable import PlatewiseKit

final class WorkoutImportTests: XCTestCase {
    private let utc = TimeZone(secondsFromGMT: 0)!
    private func options(_ unit: WeightUnit = .lb, dayFirst: Bool = false) -> WorkoutImport.Options { .init(unit: unit, dayFirst: dayFirst, timeZone: utc) }
    @MainActor private func model() -> AppModel {
        let m = AppModel(storage: Storage(root: FileManager.default.temporaryDirectory.appendingPathComponent("import-" + uid())))
        m.saveProfile(Profile()); return m
    }
    private func parse(_ text: String, _ o: WorkoutImport.Options? = nil) throws -> WorkoutImport.ParsedFile { try WorkoutImport.parse(Data(text.utf8), options: o ?? options()) }

    private let strong = """
    Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE
    2020-12-30 18:51:52,Evening Workout,2h 38m,Squat (Barbell),W,45,5,0,0,,,
    2020-12-30 18:51:52,Evening Workout,2h 38m,Squat (Barbell),1,135,5,0,0,"Deep, good","Felt ""fine\""",8.5
    2020-12-30 18:51:52,Evening Workout,2h 38m,Squat (Barbell),Rest Timer,0,0,0,90,,,
    2020-12-30 18:51:52,Evening Workout,2h 38m,Squat (Barbell),D,95,10,0,0,,,
    2020-12-30 18:51:52,Evening Workout,2h 38m,Plank,F,0,0,0,45,,,
    2020-12-30 18:51:52,Evening Workout,2h 38m,Zercher Carry Thing,1,100,8,0,0,,,
    """

    func testStrongClassic() throws {
        let f = try parse(strong)
        XCTAssertEqual(f.source, .strong); XCTAssertTrue(f.unitAssumed); XCTAssertFalse(f.dateOrderAssumed); XCTAssertEqual(f.skippedRows, 1)
        let w = try XCTUnwrap(f.workouts.first)
        XCTAssertEqual(f.workouts.count, 1)
        XCTAssertEqual(w.start, 1_609_354_312_000); XCTAssertEqual(w.end - w.start, (2 * 3600 + 38 * 60) * 1000)
        XCTAssertEqual(w.note, "Felt \"fine\""); XCTAssertEqual(w.blocks[0].note, "Deep, good")
        XCTAssertEqual(w.blocks[0].sets.map(\.type), [.warmup, .working, .drop])
        XCTAssertEqual(w.blocks[0].sets[1].rir, 1)
        XCTAssertEqual(w.blocks[0].sets[1].weightKg, toKg(135, .lb), accuracy: 1e-9)
        XCTAssertEqual(w.blocks[1].sets[0].type, .failure); XCTAssertEqual(w.blocks[1].sets[0].seconds, 45)
    }

    func testMatchImportDedupeAndUndo() throws { try MainActor.assumeIsolated {
        let m = model()
        var changes = 0; m.onDataChange = { changes += 1 }
        let file = try parse(strong)
        let plan = m.planImport(file)
        XCTAssertEqual(Set(plan.matched.compactMap(\.matched)), ["barbell-back-squat", "plank"])
        XCTAssertEqual(plan.unknown.map(\.name), ["Zercher Carry Thing"])
        XCTAssertEqual(plan.setCount, 5)
        let receipt = try m.importWorkouts(plan)
        XCTAssertEqual(changes, 1)
        XCTAssertEqual(m.sessions.count, 1); XCTAssertEqual(m.customExercises.count, 1)
        XCTAssertEqual(m.sessions[0].exercises[1].sets[0].reps, 45)
        let again = m.planImport(file)
        XCTAssertEqual(again.workouts.count, 0); XCTAssertEqual(again.duplicates, 1)
        try m.importWorkouts(again)
        XCTAssertEqual(m.sessions.count, 1)
        m.undoImport(receipt)
        XCTAssertEqual(m.sessions.count, 0); XCTAssertEqual(m.customExercises.count, 0)
    } }

    func testChoicesOverrideTheMatch() throws { try MainActor.assumeIsolated {
        let m = model()
        let plan = m.planImport(try parse(strong))
        let squat = try XCTUnwrap(plan.names.first { $0.name == "Squat (Barbell)" })
        let other = try XCTUnwrap(plan.unknown.first)
        try m.importWorkouts(plan, choices: [squat.id: .createNew, other.id: .use("farmer-carry")])
        XCTAssertEqual(m.customExercises.map(\.name), ["Squat (Barbell)"])
        XCTAssertEqual(m.sessions[0].exercises.map(\.exerciseId).last, "farmer-carry")
    } }

    func testStrongSemicolonRowUnitsAndDecimalComma() throws {
        let f = try parse("""
        Date;Workout Name;Exercise Name;Set Order;Weight;Weight Unit;Reps;RPE;Distance;Distance Unit;Seconds;Notes;Workout Notes;Workout Duration
        2018-06-25 09:45:13;"Trening 1";"Bench Press (Barbell)";1;62,5;kg;5;;;;0;"";"";1h 14m
        """, options(.lb))
        XCTAssertFalse(f.unitAssumed)
        XCTAssertEqual(f.workouts[0].blocks[0].sets[0].weightKg, 62.5)
        XCTAssertEqual(f.workouts[0].end - f.workouts[0].start, 74 * 60_000)
    }

    func testStrongNewerFormat() throws {
        let f = try parse("""
        "Workout #";"Date";"Workout Name";"Duration (sec)";"Exercise Name";"Set Order";"Weight (lbs)";"Reps";"RPE";"Distance (meters)";"Seconds";"Notes";"Workout Notes"
        "39";"2019-03-28 15:24:28";"Shoulder";"1267";"Shoulder Press (Machine)";"2";"40.0";"8";"";"";"";"";""
        "40";"2019-03-28 15:24:28";"Shoulder";"1267";"Shoulder Press (Machine)";"1";"45.0";"5";"";"";"";"";""
        """)
        XCTAssertFalse(f.unitAssumed); XCTAssertEqual(f.workouts.count, 2)
        XCTAssertEqual(f.workouts[0].end - f.workouts[0].start, 1_267_000)
    }

    func testHevy() throws { try MainActor.assumeIsolated {
        let f = try parse("""
        "title","start_time","end_time","description","exercise_title","superset_id","exercise_notes","set_index","set_type","weight_lbs","reps","distance_miles","duration_seconds","rpe"
        "Full Body 1","8 Jun 2026, 20:13","8 Jun 2026, 21:22","","Squat (Barbell)",,"",0,"warmup",45,5,,,
        "Full Body 1","8 Jun 2026, 20:13","8 Jun 2026, 21:22","","Squat (Barbell)",,"",1,"dropset",135,6,,,6
        "Full Body 1","8 Jun 2026, 20:13","8 Jun 2026, 21:22","","Side Plank",,"",0,"normal",,,,30,
        "Full Body 1","8 Jun 2026, 20:13","8 Jun 2026, 21:22","","Pull Up",,"",0,"failure",,8,,,
        "Full Body 1","8 Jun 2026, 20:13","8 Jun 2026, 21:22","","Treadmill",,"",0,"normal",,,1.5,,
        """)
        XCTAssertEqual(f.source, .hevy); XCTAssertFalse(f.unitAssumed); XCTAssertEqual(f.skippedRows, 0)
        let w = f.workouts[0]
        XCTAssertEqual(w.end - w.start, 69 * 60_000)
        XCTAssertEqual(w.blocks[0].sets.map(\.type), [.warmup, .drop]); XCTAssertEqual(w.blocks[0].sets[1].rir, 4)
        XCTAssertEqual(w.blocks[2].sets[0].type, .failure); XCTAssertEqual(w.blocks[2].sets[0].weightKg, 0)
        let plan = model().planImport(f)
        XCTAssertEqual(Set(plan.names.compactMap(\.matched)), ["barbell-back-squat", "side-plank", "pull-up", "treadmill-run"])
    } }

    func testDateFormats() throws {
        func start(_ date: String, dayFirst: Bool = false) throws -> Millis {
            try parse("title,start_time,exercise_title,set_type,weight_kg,reps\nA,\"\(date)\",Plank,normal,0,5", options(dayFirst: dayFirst)).workouts[0].start
        }
        let expected: Millis = 1_767_632_700_000 // 5 Jan 2026 17:05 UTC
        for s in ["2026-01-05 17:05:00", "2026-01-05T17:05:00Z", "2026-01-05T18:05:00+01:00", "5 Jan 2026, 17:05", "Jan 5, 2026, 5:05 PM", "5 janv. 2026 17:05", "5. März 2026, 17:05"].dropLast() { XCTAssertEqual(try start(s), expected, s) }
        XCTAssertEqual(try start("1/5/2026 17:05"), expected)
        XCTAssertEqual(try start("05.01.2026 17:05", dayFirst: true), expected)
        XCTAssertNotNil(try? start("5. März 2026, 17:05"))
        XCTAssertNil(try? start("31/02/2026 10:00"))
        // One unambiguous date settles the order for the whole file.
        let f = try parse("Date,Workout Name,Exercise Name,Set Order,Weight,Reps\n03/04/2026 10:00,A,Plank,1,0,5\n25/04/2026 10:00,A,Plank,1,0,5")
        XCTAssertFalse(f.dateOrderAssumed); XCTAssertEqual(f.workouts.count, 2)
    }

    func testAsksWhenUnsure() throws { try MainActor.assumeIsolated {
        let m = model()
        let matcher = ExerciseNameMatcher(library: m.library)
        XCTAssertNil(matcher.match("Shoulder Press (Dumbbell)"))
        XCTAssertTrue(matcher.suggestions("Shoulder Press (Dumbbell)").contains("dumbbell-shoulder-press"))
        XCTAssertNil(matcher.match("Bench Press (Cable)"))
        XCTAssertEqual(matcher.match("Bench Press (Barbell)"), "barbell-bench-press")
        XCTAssertEqual(matcher.match("Deadlift (Barbell)"), "barbell-deadlift")
        XCTAssertEqual(matcher.match("Pullups"), "pull-up")
        for (_, id) in ExerciseNameMatcher.known { XCTAssertNotNil(matcher.byId[id], id) }
    } }

    func testBadFiles() {
        for text in ["", "a,b,c\n1,2,3", "Date,Workout Name,Exercise Name,Set Order,Weight,Reps\n\"2020", "Date,Workout Name,Exercise Name,Set Order,Weight,Reps\n"] {
            XCTAssertThrowsError(try parse(text), text)
        }
    }

    func testTwentyThousandRows() throws { try MainActor.assumeIsolated {
        var text = "Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE\n"
        let names = ["Squat (Barbell)", "Bench Press (Barbell)", "Deadlift (Barbell)", "Lat Pulldown (Cable)", "Odd Machine"]
        for i in 0..<20_000 {
            let day = i / 20
            text += String(format: "20%02d-%02d-%02d 18:00:00", 20 + day / 336, day / 28 % 12 + 1, day % 28 + 1)
            text += ",Workout,1h,\(names[i / 4 % 5]),\(i % 4 + 1),100,5,0,0,,,8\n"
        }
        let m = model()
        let t0 = Date()
        let plan = m.planImport(try parse(text))
        let read = Date().timeIntervalSince(t0)
        try m.importWorkouts(plan)
        let all = Date().timeIntervalSince(t0)
        print("20000 rows: read \(read) s, saved \(all) s")
        XCTAssertEqual(m.sessions.count, 1000); XCTAssertEqual(plan.setCount, 20_000)
        XCTAssertLessThan(read, 10)
    } }

    func testDemoData() { MainActor.assumeIsolated {
        let m = model()
        let now: Millis = 1_800_000_000_000
        DemoData.seed(m, now: now)
        XCTAssertEqual(m.routines.map(\.name).sorted(), [DemoData.lowerName, DemoData.upperName])
        XCTAssertEqual(m.sessions.count, DemoData.weeks * 3)
        // The screen tests rely on a second place that is not the current one, and on measurements to chart.
        XCTAssertEqual(m.places.map(\.name), ["Gym", "Home"])
        XCTAssertEqual(m.currentPlace?.name, "Gym")
        XCTAssertEqual(m.profile?.equipment, Equipment.allCases)
        XCTAssertEqual(m.measurements(.waist).count, 6)
        XCTAssertTrue(m.sessions.allSatisfy { $0.endedAt! < now && $0.exercises.allSatisfy { m.exercise($0.exerciseId) != nil } })
        XCTAssertGreaterThan(m.sessions.first!.startedAt - m.sessions.last!.startedAt, 60 * dayMs)
        XCTAssertNotNil(m.todayRoutine); XCTAssertNil(m.active)
        XCTAssertNotNil(m.todayRoutine.flatMap { m.prescription($0.days[0].exercises[0])?.weightKg })
        // What the newer screens show in the screen tests.
        XCTAssertNotNil(m.nextTrainingDayLine(now: now.date))
        XCTAssertEqual(m.profile?.maxHeartRate, 180)
        XCTAssertTrue(m.sessions.allSatisfy { s in s.heartZones.map { $0.below >= 0 && $0.total == Int((s.endedAt! - s.startedAt) / 1000) } == true })
        XCTAssertFalse(Recovery.recovering(m.muscleRecovery(now: now)).isEmpty)
        XCTAssertTrue(m.comparison(m.sessions[0]).allSatisfy { $0.before != nil })
        XCTAssertTrue(TrainingDays.reminders(m.profile).isEmpty, "nothing that would ask for permission")
    } }
}
