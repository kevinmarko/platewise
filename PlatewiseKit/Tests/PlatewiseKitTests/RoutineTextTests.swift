import XCTest
@testable import PlatewiseKit

final class RoutineTextTests: XCTestCase {
    private let lib = Library.builtIn
    private var byId: [String: Exercise] { Dictionary(uniqueKeysWithValues: lib.map { ($0.id, $0) }) }

    /// "id sets lo-hi" per exercise, with s for seconds, r rest, i RIR, g superset. ! = check, ? = unmatched.
    private func brief(_ text: String) -> String {
        let p = RoutineText.parse(text, library: lib)
        var groups: [Int: Int] = [:]
        return p.days.map { day in
            (day.name.map { "[\($0)] " } ?? "") + day.exercises.map { e -> String in
                var s = (e.exerciseId ?? "?\(e.typed)") + (e.confidence == .check ? "!" : "")
                if let n = e.sets { s += " \(n)x" }
                if let lo = e.repLo, let hi = e.repHi { s += " \(lo)\(lo == hi ? "" : "-\(hi)")\(e.seconds ? "s" : "")" }
                if let r = e.rir { s += " i\(r)" }
                if let r = e.restSec { s += " r\(r)" }
                if let g = e.superset { let k = groups[g] ?? groups.count + 1; groups[g] = k; s += " g\(k)" }
                return s
            }.joined(separator: ", ")
        }.joined(separator: " | ")
    }

    private let cases: [(String, String)] = [
        ("Push day / Bench press 4x6-8 @ RIR 2 rest 3 min / DB shoulder press 3 x 10 / superset: lateral raise 3x15 + pushdown 3x12 / Plank 3x45s",
         "[Push day] barbell-bench-press 4x 6-8 i2 r180, dumbbell-shoulder-press 3x 10, dumbbell-lateral-raise! 3x 15 g1, triceps-pushdown 3x 12 g1, plank 3x 45s"),
        ("bench press 3x5", "barbell-bench-press 3x 5"),
        ("Bench 3 x 5", "barbell-bench-press 3x 5"),
        ("- Squat: 5x5", "barbell-back-squat 5x 5"),
        ("• Deadlift – 1×5", "barbell-deadlift 1x 5"),
        ("1. OHP 3x8", "barbell-overhead-press 3x 8"),
        ("2) RDL 3 sets of 10", "barbell-rdl 3x 10"),
        ("BSS 3x8 each leg", "bulgarian-split-squat 3x 8"),
        ("CGBP 4 x 8", "close-grip-bench-press 4x 8"),
        ("DB bench 4x10", "dumbbell-bench-press 4x 10"),
        ("BB row 4x8", "barbell-row 4x 8"),
        ("KB swing 5x20", "kettlebell-swing 5x 20"),
        ("KB press 3x6", "kettlebell-press 3x 6"),
        ("3 sets of 10 lat pulldowns", "lat-pulldown 3x 10"),
        ("Pull-ups 3xAMRAP", "pull-up 3x i0"),
        ("pullups 4 sets to failure", "pull-up 4x i0"),
        ("Chin ups AMRAP", "chin-up i0"),
        ("Deadlift 5/3/1", "barbell-deadlift 3x 1-5"),
        ("Squat 12-10-8", "barbell-back-squat 3x 8-12"),
        ("Squat 5,5,5,5,5", "barbell-back-squat 5x 5"),
        ("Bench press 135 lb 3x8", "barbell-bench-press 3x 8"),
        ("Bench press 3x8 @ 135lbs", "barbell-bench-press 3x 8"),
        ("Back squat 100kg x 5 x 3", "barbell-back-squat x?"),
        ("Back squat 3x8x135", "barbell-back-squat 3x 8"),
        ("Squat 225x5x3", "barbell-back-squat 3x 5"),
        ("Plank 3 x 1 min", "plank 3x 60s"),
        ("Side plank 45 sec", "side-plank 45s"),
        ("Farmer's walk 3x40m", "farmer-carry 3x"),
        ("Hammer curls: 3 sets x 12 reps", "hammer-curl 3x 12"),
        ("Leg press, 4x12, rest 90s", "leg-press 4x 12 r90"),
        ("Leg extension 3x15 rest 1:30", "leg-extension 3x 15 r90"),
        ("Leg curl 3x12 2 min rest", "lying-leg-curl! 3x 12 r120"),
        ("Romanian deadlift 4x8 RPE 8", "barbell-rdl 4x 8 i2"),
        ("Cable fly 3x15 2 RIR", "cable-fly 3x 15 i2"),
        ("Incline dumbbell press 3x8 to 12", "dumbbell-incline-press 3x 8-12"),
        ("Incline DB press 3 x 8–12 reps, RIR 1-2", "dumbbell-incline-press 3x 8-12 i1"),
        ("Seated cable rows 4 × 10", "seated-cable-row 4x 10"),
        ("Face pulls 3x20", "face-pull 3x 20"),
        ("tricep pushdown 3x12", "triceps-pushdown 3x 12"),
        ("Skullcrushers 3x10", "barbell-skull-crusher 3x 10"),
        ("Dips 3x8 +25 lb", "parallel-bar-dip 3x 8"),
        ("Bench presss 3x5", "barbell-bench-press! 3x 5"),
        ("Deadlfit 3x5", "barbell-deadlift! 3x 5"),
        ("paused bench press 3x3", "barbell-bench-press! 3x 3"),
        ("Zercher carousel 3x10", "?Zercher carousel 3x 10"),
        ("A1. Bench press 4x8\nA2. Barbell row 4x8\nB1) Curl 3x12\nB2) Pushdown 3x12",
         "barbell-bench-press 4x 8 g1, barbell-row 4x 8 g1, dumbbell-curl! 3x 12 g2, triceps-pushdown 3x 12 g2"),
        ("Superset:\nLateral raise 3x15\nFace pull 3x15\n\nPlank 3x30s", "dumbbell-lateral-raise! 3x 15 g1, face-pull 3x 15 g1, plank 3x 30s"),
        ("Curls 3x10 superset with pushdowns 3x10", "dumbbell-curl! 3x 10 g1, triceps-pushdown 3x 10 g1"),
        ("Curl 3x10\nsuperset with pushdown 3x10", "dumbbell-curl! 3x 10 g1, triceps-pushdown 3x 10 g1"),
        ("bench 3x5, squat 3x5, deadlift 1x5", "barbell-bench-press 3x 5, barbell-back-squat 3x 5, barbell-deadlift 1x 5"),
        ("bench, squat, deadlift", "barbell-bench-press, barbell-back-squat, barbell-deadlift"),
        ("Bench press\t4\t8", "barbell-bench-press!"),
        ("DAY 1 - CHEST\nbench press 4x8\n\nDAY 2 - BACK\nbarbell row 4x8", "[DAY 1 - CHEST] barbell-bench-press 4x 8 | [DAY 2 - BACK] barbell-row 4x 8"),
        ("Monday:\nsquat 5x5\nWednesday:\nbench 5x5\nFriday:\ndeadlift 3x5", "[Monday] barbell-back-squat 5x 5 | [Wednesday] barbell-bench-press 5x 5 | [Friday] barbell-deadlift 3x 5"),
        ("## Upper\n* **Bench press** 3x8\n## Lower\n* Squat 3x8", "[Upper] barbell-bench-press 3x 8 | [Lower] barbell-back-squat 3x 8"),
        ("Pull: barbell row 4x8, lat pulldown 3x10", "[Pull] barbell-row 4x 8, lat-pulldown 3x 10"),
        ("Legs\nSquat 3x8\nLeg press 3x12", "[Legs] barbell-back-squat 3x 8, leg-press 3x 12"),
        ("Workout A\nSquat 3x5\nWorkout B\nDeadlift 3x5", "[Workout A] barbell-back-squat 3x 5 | [Workout B] barbell-deadlift 3x 5"),
        ("Hey! Here is what I want you to do this week, take your time and focus on form.\nbench press 3x8\nDrink plenty of water and get good sleep every single night.",
         "barbell-bench-press 3x 8"),
        ("Bench press - 3x8 - pause at the chest", "barbell-bench-press 3x 8"),
        ("Bench press (slow) 3 x 8 (rest 2 min)", "barbell-bench-press 3x 8 r120"),
        ("Bench press: sets: 4 reps: 6-8", "barbell-bench-press 4x 6-8"),
        ("Walking lunges 3 x 12/leg", "walking-lunge 3x 12"),
        ("Hip thrust 3x10 @ 70%", "barbell-hip-thrust 3x 10"),
        ("Squat tempo 3-1-1 3x8", "barbell-back-squat 3x 8"),
        ("Goblet squat x12", "goblet-squat 12"),
        ("4x8 bench press", "barbell-bench-press 4x 8"),
        ("bench 5x5 r180 rir1", "barbell-bench-press 5x 5 i1 r180"),
        ("SQUAT 5 SETS OF 5", "barbell-back-squat 5x 5"),
        ("Lying leg curl 3x10-15", "lying-leg-curl 3x 10-15"),
        ("Pec deck 2 x 15", "pec-deck 2x 15"),
        ("Warm up: 5 min on the bike\nfinisher: 100 push ups", "push-up 100"),
        ("Weighted pull-ups 4x6-8", "pull-up 4x 6-8"),
        ("", ""),
        ("   \n\n  ", ""),
    ]

    func testRealisticInputs() {
        XCTAssertGreaterThanOrEqual(cases.count, 60)
        for (input, want) in cases {
            // "x?" marks cases where only the exercise and no crash are promised.
            if want.hasSuffix(" x?") { XCTAssertEqual(RoutineText.parse(input, library: lib).exercises.first?.exerciseId, String(want.dropLast(3)), input) }
            else { XCTAssertEqual(brief(input), want, input) }
        }
    }

    func testNotesAndNames() {
        let p = RoutineText.parse("Arm day\nDips 3x8 +25 lb\nBench press 3x5 @ 135 lb\nLunge 3x8 each side\nDeadlift 5/3/1", library: lib)
        XCTAssertEqual(p.exercises.map(\.note), ["Add 25 lb", "135 lb", "Each side", "Reps 5/3/1"])
        XCTAssertEqual(RoutineText.makeRoutine(p, library: lib, goal: .general)?.name, "Arm day")
        let two = RoutineText.parse("Summer split\nPush\nbench 3x5\nPull\nrow 3x5", library: lib)
        XCTAssertEqual(two.days.map(\.name), ["Push", "Pull"])
    }

    func testDefaultsAndUnmatched() throws {
        let p = RoutineText.parse("bench press\nZercher carousel 3x10\nplank 3x10\ncurl 30s", library: lib)
        XCTAssertEqual(p.exercises.map(\.confidence), [.sure, .none, .sure, .check])
        let r = try XCTUnwrap(RoutineText.makeRoutine(p, library: lib, goal: .muscle, takenNames: ["My routine"]))
        XCTAssertEqual(r.name, "My routine 2"); XCTAssertEqual(r.days[0].exercises.count, 3)
        let usual = RoutineLogic.newExercise(byId["barbell-bench-press"]!), got = r.days[0].exercises[0]
        XCTAssertEqual([got.sets, got.repLo, got.repHi, got.rir, got.restSec], [usual.sets, usual.repLo, usual.repHi, usual.rir, usual.restSec])
        XCTAssertEqual(r.days[0].exercises[2].note, "30 s each set")
        let fixed = RoutineText.applying(["Zercher carousel": .use("cable-curl"), "plank": .skip], to: p)
        XCTAssertEqual(RoutineText.makeRoutine(fixed, library: lib, goal: .general)?.days[0].exercises.map(\.exerciseId), ["barbell-bench-press", "cable-curl", "dumbbell-curl"])
        XCTAssertNil(RoutineText.makeRoutine(RoutineText.parse("Zercher carousel 3x10", library: lib), library: lib, goal: .general))
    }

    func testHostileAndHugeText() {
        let nasty = [
            String(repeating: "bench press 3x10\n", count: 5000), String(repeating: "x", count: 500_000), String(repeating: "9", count: 100_000),
            String(repeating: "1x", count: 20_000), String(repeating: "(", count: 20_000), String(repeating: "- ", count: 20_000),
            String(repeating: "Day 1\n", count: 3000), String(repeating: "bench, ", count: 5000), String(repeating: "zzz qqq 3x3 + ", count: 2000),
            "bench 999999999999999999999x99999999999999999999", "squat 0x0 rest 0 rir 99", "\u{0}\u{1}\u{FFFD}🏋️‍♀️ 3x10 %%% $1 \\1", "e\u{301}" + String(repeating: "\u{301}", count: 50_000),
            String(repeating: "A1. ", count: 3000), String(repeating: "5/", count: 3000), "A1. x\nA1. y\n: : :\n+++\n&&&\nsuperset:\nsuperset:",
        ]
        let start = Date()
        for text in nasty {
            let p = RoutineText.parse(text, library: lib)
            XCTAssertLessThanOrEqual(p.exercises.count, 14 * 40)
            for e in p.exercises { XCTAssertLessThanOrEqual(e.sets ?? 1, 20); XCTAssertLessThanOrEqual(e.repHi ?? 1, Cardio.maxSeconds); XCTAssertLessThanOrEqual(e.restSec ?? 1, 900) }
            _ = RoutineText.makeRoutine(p, library: lib, goal: .general)
        }
        // Generous, for a slow debug build on a small machine.
        XCTAssertLessThan(Date().timeIntervalSince(start), 30)
    }

    private func roundTrip(_ r: Routine, library: [Exercise], file: StaticString = #filePath, line: UInt = #line) {
        let text = RoutineText.share(r, library: library)
        let p = RoutineText.parse(text, library: library)
        XCTAssertEqual(p.exercises.filter { $0.confidence != .sure }.map(\.typed), [], text, file: file, line: line)
        XCTAssertEqual(p.ignored, [], file: file, line: line)
        guard let back = RoutineText.makeRoutine(p, library: library, goal: r.goal) else { return XCTFail("nothing read\n\(text)", file: file, line: line) }
        XCTAssertEqual(RoutineText.share(back, library: library), text, file: file, line: line)
        func strip(_ x: Routine) -> [String] {
            x.days.flatMap { d in [d.name] + d.exercises.enumerated().map { i, e in "\(e.exerciseId) \(e.sets) \(e.repLo) \(e.repHi) \(e.rir) \(e.restSec) \(e.note ?? "-") \(RoutineLogic.linkedToNext(d.exercises, i))" } }
        }
        XCTAssertEqual(back.name, r.name, file: file, line: line)
        XCTAssertEqual(strip(back), strip(r), text, file: file, line: line)
    }

    func testShareRoundTripReadyMade() throws {
        var built = 0
        for goal in Goal.allCases {
            for days in 2...6 {
                for equipment in [Equipment.allCases, [.dumbbell, .bench], [.bodyweight]] {
                    var p = Profile(); p.goal = goal; p.daysPerWeek = days; p.equipment = equipment; p.screeningAt = nowMs()
                    roundTrip(try Coach.buildPlan(profile: p, library: lib, now: nowMs()), library: lib)
                    built += 1
                }
            }
        }
        XCTAssertEqual(built, 45)
    }

    func testShareRoundTripEveryExerciseAndCustom() {
        let odd = Exercise(id: "c1", name: "21s, curl + press / 3x10: (my) way", pattern: .isolation, primary: [.biceps], equipment: [], loading: .single, compound: false, custom: true)
        let all = lib + [odd]
        for start in stride(from: 0, to: all.count, by: 30) {
            var list = all[start..<min(start + 30, all.count)].map(RoutineLogic.newExercise)
            if list.count > 4 {
                RoutineLogic.setLink(&list, 0, on: true); RoutineLogic.setLink(&list, 1, on: true); RoutineLogic.setLink(&list, 3, on: true)
                list[2].note = "135 lb, slow; 3x10 / each side + note: twice"
                list[4].repLo = 8; list[4].repHi = 8; list[4].restSec = 0
                // Shared cardio carries no reps in reserve.
                if !lib.contains(where: { $0.id == list[4].exerciseId && $0.isCardio }) { list[4].rir = 0 }
            }
            roundTrip(Routine(name: "Mine: A / B", goal: .general, days: [RoutineDay(name: "Heavy, day", exercises: list), RoutineDay(name: "Empty")]), library: all)
        }
        roundTrip(Routine(name: "Solo", goal: .general, days: [RoutineDay(name: "Solo", exercises: [RoutineLogic.newExercise(odd)])]), library: all)
    }

    func testDraftIsLimitedAndRefusesMedical() {
        let p = RoutineDraft.read("Sure! Here you go:\nDay: Push\nBarbell bench press: 12 x 50-100, rest 900 s, note: 225 lb\nPlank (seconds): 3 x 600 s, rest 5 s\nMoon dance: 3 x 10", library: lib, owned: nil)
        XCTAssertEqual(p.days.count, 1); XCTAssertEqual(p.ignored, [])
        let a = p.exercises[0], b = p.exercises[1]
        XCTAssertEqual([a.sets, a.repLo, a.repHi, a.restSec], [6, 30, 30, 240]); XCTAssertNil(a.note)
        XCTAssertEqual([b.repHi, b.restSec], [240, 10])
        XCTAssertEqual(p.exercises[2].confidence, .none)
        for t in ["My knee hurts, give me something", "rehab after surgery", "I have high blood pressure", "workout for lower back pain", "I'm pregnant"] { XCTAssertTrue(RoutineDraft.isMedical(t), t) }
        for t in ["Three day push pull legs with dumbbells", "Bigger back and shoulders, 45 minutes", "painless to set up, I paint houses"] { XCTAssertFalse(RoutineDraft.isMedical(t), t) }
        XCTAssertFalse(RoutineDraft.exerciseList(lib, owned: [.dumbbell]).contains("Barbell back squat"))
        XCTAssertLessThan(RoutineDraft.instructions(lib, owned: nil).count, 5000)
    }
}
