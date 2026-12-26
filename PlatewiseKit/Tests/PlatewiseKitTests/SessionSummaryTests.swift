import XCTest
@testable import PlatewiseKit

final class SessionSummaryTests: XCTestCase {
    private let library = Library.builtIn
    private func find(_ id: String) -> Exercise? { library.first { $0.id == id } }

    private func set(_ kg: Double, _ reps: Int, _ type: SetType = .working, done: Bool = true) -> SetLog {
        SetLog(type: type, weightKg: kg, reps: reps, done: done)
    }
    private func entry(_ id: String, _ sets: [SetLog]) -> SessionExercise { SessionExercise(exerciseId: id, sets: sets) }
    private func session(_ id: String, day: Double, _ exercises: [SessionExercise], name: String = "Push", minutes: Double = 45) -> Session {
        Session(id: id, name: name, startedAt: day * dayMs, endedAt: day * dayMs + minutes * 60_000, exercises: exercises)
    }
    private func compare(_ s: Session, _ history: [Session]) -> [ExerciseComparison] {
        SessionComparison.compare(s, sessions: history, exercise: find)
    }
    private func texts(_ c: ExerciseComparison, _ unit: WeightUnit = .kg) -> [String] { c.rows(unit).map { "\($0.label): \($0.text)" } }

    func testComparesWithTheLatestEarlierTimeWithoutWarmups() {
        let oldest = session("a", day: 1, [entry("barbell-bench-press", [set(40, 5)])])
        let last = session("b", day: 2, [entry("barbell-bench-press", [set(100, 10, .warmup), set(60, 8), set(60, 8), set(70, 8, done: false)])])
        let later = session("d", day: 9, [entry("barbell-bench-press", [set(200, 5)])])
        let now = session("c", day: 3, [entry("barbell-bench-press", [set(20, 10, .warmup), set(62.5, 8), set(62.5, 7)])])
        let c = compare(now, [later, now, oldest, last])
        XCTAssertEqual(c.count, 1)
        XCTAssertEqual(c[0].beforeDate, last.startedAt)
        XCTAssertEqual(texts(c[0]), ["Sets: 2, same", "Total reps: 15, down 1", "Top weight: 62.5 kg, up 2.5 kg", "Total weight: 938 kg, down 22 kg"])
    }

    func testSkipsWorkoutsWhereItWasOnlyWarmedUpOrNotDone() {
        let real = session("a", day: 1, [entry("barbell-bench-press", [set(60, 8)])])
        let warmOnly = session("b", day: 2, [entry("barbell-bench-press", [set(20, 8, .warmup), set(60, 8, done: false)])])
        let now = session("c", day: 3, [entry("barbell-bench-press", [set(60, 8)])])
        let c = compare(now, [now, warmOnly, real])
        XCTAssertEqual(c[0].beforeDate, real.startedAt)
        XCTAssertEqual(texts(c[0]), ["Sets: 1, same", "Total reps: 8, same", "Top weight: 60 kg, same", "Total weight: 480 kg, same"])
    }

    func testFirstTimeAndRepeatedEntries() {
        let now = session("c", day: 3, [entry("barbell-bench-press", [set(60, 8)]), entry("push-up", [set(0, 20, .warmup)]), entry("barbell-bench-press", [set(50, 10)])])
        let c = compare(now, [now])
        XCTAssertEqual(c.map(\.id), ["barbell-bench-press"], "warm-up only exercises are left out")
        XCTAssertNil(c[0].before); XCTAssertNil(c[0].beforeDate)
        XCTAssertEqual(texts(c[0]), ["Sets: 2", "Total reps: 18", "Top weight: 60 kg", "Total weight: 980 kg"])
    }

    func testPerHandCountsBothAndShowsPounds() {
        let old = session("a", day: 1, [entry("dumbbell-bench-press", [set(toKg(40, .lb), 10)])])
        let now = session("b", day: 2, [entry("dumbbell-bench-press", [set(toKg(45, .lb), 10)])])
        XCTAssertEqual(texts(compare(now, [old])[0], .lb), ["Sets: 1, same", "Total reps: 10, same", "Top weight: 45 lb in each hand, up 5 lb", "Total weight: 900 lb, up 100 lb"])
    }

    func testBodyweightWithAndWithoutAddedLoad() {
        let old = session("a", day: 1, [entry("push-up", [set(0, 15)])])
        let now = session("b", day: 2, [entry("push-up", [set(0, 12)])])
        XCTAssertEqual(texts(compare(now, [old])[0]), ["Sets: 1, same", "Total reps: 12, down 3"])

        let loaded = session("c", day: 3, [entry("push-up", [set(10, 12)])])
        XCTAssertEqual(texts(compare(loaded, [now, old])[0]), ["Sets: 1, same", "Total reps: 12, same", "Top added weight: 10 kg, up 10 kg", "Total added weight: 120 kg, up 120 kg"])
    }

    func testSecondsNeverBecomeWeightMoved() {
        let old = session("a", day: 1, [entry("wall-sit", [set(0, 45), set(0, 30)])])
        let now = session("b", day: 2, [entry("wall-sit", [set(0, 50), set(0, 20)])])
        XCTAssertEqual(texts(compare(now, [old])[0]), ["Sets: 2, same", "Total time: 70 seconds, down 5 seconds", "Longest set: 50 seconds, up 5 seconds"])
    }

    func testAssistanceIsNotAHeavierWeightAndBandsHaveNoTotal() {
        let old = session("a", day: 1, [entry("assisted-dip", [set(30, 8)]), entry("band-squat", [set(10, 10)])])
        let now = session("b", day: 2, [entry("assisted-dip", [set(20, 8), set(25, 8)]), entry("band-squat", [set(10, 12)])])
        let c = compare(now, [old])
        XCTAssertEqual(texts(c[0]), ["Sets: 2, up 1", "Total reps: 16, up 8", "Least assistance: 20 kg, down 10 kg"])
        XCTAssertEqual(texts(c[1]), ["Sets: 1, same", "Total reps: 12, up 2", "Top weight: 10 kg, same"])
        let card = WorkoutShareCard(session: now, sessions: [old, now], library: library, unit: .kg)
        XCTAssertEqual(card.exercises[0].text, "20 kg assistance, 8 reps")
    }

    func testCardTotalsTopSetsAndRecords() {
        let old = session("a", day: 1, [entry("barbell-bench-press", [set(60, 8)])])
        var now = session("b", day: 2, [
            entry("barbell-bench-press", [set(100, 1, .warmup), set(70, 5), set(70, 8), set(65, 10)]),
            entry("dumbbell-curl", [set(10, 12)]),
            entry("wall-sit", [set(0, 60)])], minutes: 65)
        now.note = "secret note"; now.fatigue = 4
        now.review = [ReviewNote(kind: .watch, text: "secret review")]
        let later = session("c", day: 3, [entry("barbell-bench-press", [set(90, 8)])])
        let card = WorkoutShareCard(session: now, sessions: [later, now, old], library: library, unit: .kg)
        XCTAssertEqual(card.name, "Push"); XCTAssertEqual(card.duration, "1 h 5 min"); XCTAssertEqual(card.sets, 5)
        XCTAssertEqual(card.totalWeight, "\(1800.formatted()) kg", "560 + 350 + 650 + both curls 240")
        XCTAssertEqual(card.exercises.map(\.text), ["70 kg, 8 reps", "10 kg in each hand, 12 reps", "Bodyweight, 60 seconds"])
        XCTAssertEqual(card.recordCount, 3, "a later, heavier workout does not take the day's records away")
        XCTAssertEqual(card.records[1], "Barbell bench press: heaviest set, 70 kg, 5 reps")
        XCTAssertEqual(card.moreExercises, 0); XCTAssertEqual(card.moreRecords, 0)
        let all = "\(card)" + card.spoken(day: "Friday")
        XCTAssertFalse(all.contains("secret"))
    }

    func testCardCapsLongWorkouts() {
        let ids = library.filter { $0.loading == .barbell }.prefix(11).map(\.id)
        let old = session("a", day: 1, ids.map { entry($0, [set(40, 5)]) })
        let now = session("b", day: 2, ids.map { entry($0, [set(50, 5)]) })
        let card = WorkoutShareCard(session: now, sessions: [now, old], library: library, unit: .lb)
        XCTAssertEqual(card.exercises.count, 8); XCTAssertEqual(card.moreExercises, 3)
        XCTAssertEqual(card.records.count, 4); XCTAssertEqual(card.moreRecords, card.recordCount - 4)
        XCTAssertEqual(card.exercises[0].text, "110.25 lb, 5 reps")
        XCTAssertTrue(card.spoken(day: "Friday").hasSuffix("and 3 more"))
    }

    func testCardWithNoWeightMovedLeavesTheTotalOut() {
        let now = session("a", day: 1, [entry("push-up", [set(0, 20)])])
        let card = WorkoutShareCard(session: now, sessions: [now], library: library, unit: .lb)
        XCTAssertNil(card.totalWeight); XCTAssertEqual(card.recordCount, 0)
        XCTAssertEqual(card.exercises, [WorkoutShareCard.TopSet(name: "Push-up", text: "Bodyweight, 20 reps")])
    }
}
