import XCTest
@testable import PlatewiseKit

final class ProgressReviewTests: XCTestCase {
    private let library = Library.builtIn
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.locale = Locale(identifier: "en_US_POSIX")
        return c
    }()

    private func date(_ month: Int, _ day: Int, _ year: Int = 2026, hour: Int = 12) -> Millis {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!.ms
    }
    private func set(_ kg: Double, _ reps: Int, _ type: SetType = .working, done: Bool = true) -> SetLog {
        SetLog(type: type, weightKg: kg, reps: reps, done: done)
    }
    private func entry(_ id: String, _ sets: [SetLog]) -> SessionExercise { SessionExercise(exerciseId: id, sets: sets) }
    private func session(_ month: Int, _ day: Int, _ exercises: [SessionExercise], routine: String? = "r", minutes: Double = 45, deload: Bool? = nil) -> Session {
        let t = date(month, day)
        return Session(id: "s\(month)-\(day)", name: "Push", routineId: routine, startedAt: t, endedAt: t + minutes * 60_000, isDeload: deload, exercises: exercises)
    }
    private func bench(_ kg: Double, _ reps: Int = 5) -> SessionExercise { entry("barbell-bench-press", [set(kg, reps)]) }

    private func review(_ month: Int, _ sessions: [Session], now: Millis, unit: WeightUnit = .kg) -> MonthReview {
        MonthReview(month: date(month, 1).date, sessions: sessions, library: library, unit: unit, now: now, calendar: calendar)
    }
    private func lines(_ items: [MonthReview.Item]) -> [String] {
        items.map { "\($0.name): \($0.value)" + ($0.change.map { ", \($0)" } ?? "") }
    }
    private func routine(_ ids: [String]) -> Routine {
        Routine(id: "r", name: "Push", goal: .general, days: [RoutineDay(name: "A", exercises: ids.map {
            RoutineExercise(exerciseId: $0, sets: 3, repLo: 5, repHi: 8, rir: 2, restSec: 90)
        })])
    }
    private func progress(_ ids: [String], _ sessions: [Session], unit: WeightUnit = .kg, library: [Exercise]? = nil) -> RoutineProgress {
        RoutineProgress(routine: routine(ids), sessions: sessions, library: library ?? self.library, unit: unit, now: date(12, 24), calendar: calendar)
    }

    // MARK: Month

    func testMonthsRunFromTheFirstWorkoutToNow() {
        let months = MonthReview.months(sessions: [session(10, 20, [])], now: date(12, 24), calendar: calendar)
        XCTAssertEqual(months, [date(12, 1, hour: 0).date, date(11, 1, hour: 0).date, date(10, 1, hour: 0).date])
        XCTAssertEqual(MonthReview.months(sessions: [], now: date(12, 24), calendar: calendar).count, 1)
    }

    func testFinishedMonthComparesWithTheWholeMonthBefore() {
        let sessions = [
            session(10, 2, [bench(100)], minutes: 30),
            session(11, 3, [entry("barbell-bench-press", [set(40, 8, .warmup), set(105, 5), set(105, 5), set(105, 5, done: false)])], minutes: 40),
            session(11, 28, [bench(100), entry("push-up", [set(0, 20)])], minutes: 30),
            session(12, 1, [bench(100)])
        ]
        let r = review(11, sessions, now: date(12, 24))
        XCTAssertEqual(r.heading, "November 2026")
        XCTAssertNil(r.emptyText)
        XCTAssertEqual(r.comparisonText, "Compared with October.")
        XCTAssertEqual(lines(r.totals), [
            "Workouts: 2, 1 more than October",
            "Time: 1 h 10 min, 40 min more than October",
            "Sets: 4, 3 more than October",
            "Total weight: \(1550.formatted()) kg, \(1050.formatted()) kg more than October",
            // November 3 beat the heaviest set and the estimate.
            "Records set: 2, 2 more than October"
        ])
        XCTAssertEqual(r.muscles.first.map { "\($0.name): \($0.value), \($0.change ?? "")" }, "Chest: 4 sets, 3 more than October")
        XCTAssertEqual(lines(r.exercises), ["Bench Press: 2 workouts, 1 more than October", "Push-Up: 1 workout, 1 more than October"].map {
            $0.replacingOccurrences(of: "Bench Press", with: library.first { $0.id == "barbell-bench-press" }!.name)
              .replacingOccurrences(of: "Push-Up", with: library.first { $0.id == "push-up" }!.name)
        })
    }

    func testMonthInProgressComparesWithTheSameDays() {
        let sessions = [session(11, 5, [bench(100)]), session(11, 24, [bench(100)]), session(11, 25, [bench(100)]), session(12, 2, [bench(100)])]
        let r = review(12, sessions, now: date(12, 24))
        XCTAssertEqual(r.heading, "December So Far")
        XCTAssertEqual(r.comparisonText, "December is not over, so it is compared with Nov 1 to 24.")
        XCTAssertEqual(r.totals.first?.change, "1 fewer than Nov 1 to 24")
        XCTAssertEqual(r.totals[1].change, "45 min less than Nov 1 to 24")
    }

    func testMonthInProgressPastTheEndOfAShorterMonthUsesAllOfIt() {
        let sessions = [session(2, 28, [bench(100)]), session(3, 2, [bench(100)])]
        let r = review(3, sessions, now: date(3, 30))
        XCTAssertTrue(r.comparisonText.hasPrefix("March is not over. It is compared with all of February."))
        XCTAssertEqual(r.totals.first?.change, "Same as February")
    }

    func testNothingToCompareWith() {
        let first = review(12, [session(12, 2, [bench(100)])], now: date(12, 24))
        XCTAssertEqual(first.comparisonText, "This is your first month of workouts, so there is nothing to compare with yet.")
        XCTAssertTrue(first.totals.allSatisfy { $0.change == nil })

        let gap = review(12, [session(10, 2, [bench(100)]), session(12, 2, [bench(100)])], now: date(12, 24))
        XCTAssertEqual(gap.comparisonText, "You logged no workouts from Nov 1 to 24, so there is nothing to compare with.")

        let empty = review(12, [session(11, 2, [bench(100)])], now: date(12, 24))
        XCTAssertEqual(empty.emptyText, "No workouts in December yet.")
        XCTAssertTrue(empty.totals.isEmpty)
        XCTAssertEqual(review(10, [session(9, 2, [bench(100)])], now: date(12, 24)).emptyText, "No workouts in October.")
    }

    func testSaysWhenTheMonthBeforeWasNotFull() {
        let r = review(12, [session(11, 20, [bench(100)]), session(12, 2, [bench(100)])], now: date(12, 24))
        XCTAssertEqual(r.comparisonText, "December is not over, so it is compared with Nov 1 to 24. Your first workout here was on Nov 20, so November is not a full month.")
    }

    func testHoldsBandsAndAssistanceAddNoWeight() {
        let r = review(12, [session(12, 2, [entry("wall-sit", [set(20, 60)]), entry("assisted-dip", [set(30, 8)]), entry("band-squat", [set(10, 10)])])], now: date(12, 24))
        XCTAssertNil(r.totals.first { $0.id == "weight" })
        XCTAssertEqual(r.totals.first { $0.id == "sets" }?.value, "3")
    }

    // MARK: Routine

    func testEstimateSinceTheFirstTime() {
        let p = progress(["barbell-bench-press"], [
            session(10, 1, [bench(100)]), session(11, 1, [bench(120)]), session(12, 1, [bench(110)]),
            session(12, 5, [bench(200)], routine: "other")
        ])
        XCTAssertEqual(p.intro, "You have done this routine 3 times since Oct 1.")
        XCTAssertEqual(p.items[0].metric, .estimate)
        XCTAssertEqual(p.items[0].points.map(\.value), [116.5, 140, 128.5])
        XCTAssertEqual(p.items[0].sentences, [
            "Up about 12 kg since Oct 1, from 116.5 to 128.5 kg estimated 1-rep max.",
            "First: 100 kg, 5 reps. Latest, on Dec 1: 110 kg, 5 reps.",
            "Your best was on Nov 1: 120 kg, 5 reps."
        ])
    }

    func testRepsTimeAndAssistanceFitTheExercise() {
        let p = progress(["push-up", "wall-sit", "assisted-dip"], [
            session(10, 1, [entry("push-up", [set(0, 8)]), entry("wall-sit", [set(0, 30)]), entry("assisted-dip", [set(30, 8)])]),
            session(12, 1, [entry("push-up", [set(0, 11), set(0, 9)]), entry("wall-sit", [set(0, 45)]), entry("assisted-dip", [set(20, 8), set(25, 8)])])
        ])
        XCTAssertEqual(p.items.map(\.metric), [.reps, .time, .assistance])
        XCTAssertEqual(p.items.map(\.sentences.first), [
            "Up 3 reps since Oct 1: your best set went from 8 to 11 reps.",
            "Up 15 seconds since Oct 1: your longest set went from 30 to 45 seconds.",
            "Down 10 kg of assistance since Oct 1, from 30 to 20 kg."
        ])
        XCTAssertEqual(p.items[2].sentences.count, 2, "less assistance is the best, so nothing extra to say")
    }

    func testCardioIsTimeAndDistanceNotRepsOrAHold() {
        func run(_ seconds: Int, _ meters: Double?, done: Bool = true) -> SetLog { SetLog(weightKg: 0, reps: seconds, done: done, distanceM: meters) }
        let p = progress(["treadmill-run", "rowing-machine"], [
            session(10, 1, [entry("treadmill-run", [run(1200, 3000)]), entry("rowing-machine", [run(0, 1000)])]),
            session(11, 1, [entry("treadmill-run", [run(1810, 5000)])]),
            session(12, 1, [entry("treadmill-run", [run(1500, 4000)]), entry("rowing-machine", [run(0, 2000)])])
        ])
        let treadmill = p.items[0]
        XCTAssertEqual(treadmill.metric, .cardio)
        XCTAssertEqual(treadmill.unitName, "minutes")
        XCTAssertEqual(treadmill.points.map(\.value), [20, 30.17, 25])
        XCTAssertEqual(treadmill.sentences, [
            "Up 5:00 since Oct 1: your longest time went from 20:00 to 25:00.",
            "First: 20:00, 3 km, 6:40 /km. Latest, on Dec 1: 25:00, 4 km, 6:15 /km.",
            "Your longest was on Nov 1: 30:10, 5 km, 6:02 /km."
        ])
        // Only distances were ever logged, so the distance is charted.
        let rower = p.items[1]
        XCTAssertEqual(rower.metric, .distance)
        XCTAssertEqual(rower.unitName, "m")
        XCTAssertEqual(rower.sentences, [
            "Up 1000 m since Oct 1: your longest distance went from 1000 to 2000 m.",
            "First: 1000 m. Latest, on Dec 1: 2000 m."
        ])
    }

    func testTooLittleData() {
        XCTAssertTrue(progress(["push-up"], []).intro.hasPrefix("You have not done this routine yet."))
        XCTAssertTrue(progress(["push-up"], []).items.isEmpty)

        let p = progress(["push-up", "wall-sit"], [session(10, 1, [entry("push-up", [set(0, 8)]), entry("wall-sit", [set(0, 30, .warmup)])])])
        XCTAssertEqual(p.intro, "You have done this routine once, on Oct 1.")
        XCTAssertEqual(p.items[0].sentences, ["Done once, on Oct 1: Bodyweight, 8 reps. Do it again to see a change."])
        XCTAssertEqual(p.items[1].sentences, ["Not logged in this routine yet."])
    }

    func testDeloadWorkoutsAreLeftOut() {
        let p = progress(["barbell-bench-press"], [session(10, 1, [bench(100)]), session(11, 1, [bench(100)]), session(12, 1, [bench(60)], deload: true)])
        XCTAssertEqual(p.items[0].points.count, 2)
        XCTAssertEqual(p.note, "Deload workouts are left out.")
        XCTAssertEqual(p.items[0].sentences.first, "About the same since Oct 1: estimated 1-rep max 116.5 kg then, 116.5 kg at the latest workout.")
    }

    func testDatesFromAnotherYearSayTheYear() {
        let old = Session(id: "old", name: "Push", routineId: "r", startedAt: date(6, 3, 2025), endedAt: date(6, 3, 2025) + 60_000, exercises: [bench(100)])
        XCTAssertEqual(progress(["barbell-bench-press"], [old]).intro, "You have done this routine once, on Jun 3, 2025.")
    }

    func testDefaultRoutine() {
        let a = routine([]), b = Routine(id: "b", name: "Pull", goal: .general, days: [])
        XCTAssertEqual(RoutineProgress.defaultRoutine([b, a], sessions: [session(10, 1, [])], activeId: "b"), "r")
        XCTAssertEqual(RoutineProgress.defaultRoutine([b, a], sessions: [session(10, 1, [])], activeId: "r"), "r")
        XCTAssertEqual(RoutineProgress.defaultRoutine([b, a], sessions: [], activeId: "r"), "r")
        XCTAssertNil(RoutineProgress.defaultRoutine([], sessions: [], activeId: nil))
    }
}
