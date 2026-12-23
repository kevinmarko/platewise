import XCTest
@testable import PlatewiseKit

@MainActor final class WidgetShortcutTests: XCTestCase {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pw-widget-\(uid())")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }
    private func model(routine: Bool = true, sets: Int = 2) throws -> AppModel {
        let m = AppModel(storage: Storage(root: try folder()))
        m.saveProfile(Profile())
        if routine {
            m.addRoutine(Routine(id: "r1", name: "Full body", goal: .general, days: [RoutineDay(id: "d1", name: "A", exercises: [
                RoutineExercise(exerciseId: "barbell-bench-press", sets: sets, repLo: 8, repHi: 10, rir: 2, restSec: 120)])]))
        }
        return m
    }
    private var utc: Calendar {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c
    }
    private func date(_ text: String) -> Date { ISO8601DateFormatter().date(from: text)! }

    func testSnapshotFileRoundTripAndChangeDetection() async throws {
        let m = try model(), dir = try folder()
        let snap = m.widgetSnapshot()
        XCTAssertEqual(snap.next?.title, "Full body")
        XCTAssertNil(WidgetSnapshot.read(from: dir))
        XCTAssertTrue(snap.write(to: dir))
        XCTAssertFalse(snap.write(to: dir))
        XCTAssertEqual(WidgetSnapshot.read(from: dir), snap)
        try m.startWorkout(routineId: "r1", dayId: "d1")
        XCTAssertNotNil(m.widgetSnapshot().active)
        XCTAssertTrue(m.widgetSnapshot().write(to: dir))
    }
    func testNoProfile() async throws {
        let m = AppModel(storage: Storage(root: try folder()))
        XCTAssertFalse(m.widgetSnapshot().ready)
        XCTAssertFalse(m.startNextFromShortcut().openWorkout)
    }
    func testWeekCountsAndRollsOver() async {
        // 2026-12-21 is a Monday.
        let snap = WidgetSnapshot(ready: true, workouts: [date("2026-12-20T23:00:00Z").ms, date("2026-12-21T07:00:00Z").ms, date("2026-12-23T07:00:00Z").ms])
        let week = snap.week(at: date("2026-12-23T12:00:00Z"), calendar: utc)
        XCTAssertEqual(week.done, 2)
        XCTAssertEqual(week.trained, [true, false, true, false, false, false, false])
        XCTAssertEqual(week.today, 2)
        XCTAssertEqual(snap.week(at: date("2026-12-28T00:00:00Z"), calendar: utc).done, 0)
    }
    func testTimelineDatesAreMidnights() async {
        let dates = WidgetSnapshot.timelineDates(from: date("2026-12-23T12:00:00Z"), calendar: utc)
        XCTAssertEqual(dates.count, 8)
        XCTAssertEqual(dates[1], date("2026-12-24T00:00:00Z"))
        XCTAssertEqual(dates[5], date("2026-12-28T00:00:00Z"))
    }
    func testStartLogAndRest() async throws {
        let m = try model()
        XCTAssertEqual(m.logCurrentSetFromShortcut().text, "No workout is in progress.")
        XCTAssertTrue(m.startNextFromShortcut().openWorkout)
        XCTAssertTrue(m.startNextFromShortcut().text.contains("already in progress"))
        XCTAssertEqual(m.skipRestFromShortcut().text, "No rest timer is running.")
        var logged = 0
        while m.unloggedSets > 0 && logged < 20 {
            XCTAssertTrue(m.logCurrentSetFromShortcut().text.hasPrefix("Logged Barbell"))
            logged += 1
            if logged == 1 {
                XCTAssertTrue(m.addRestFromShortcut(30).text.hasPrefix("Added 30 seconds"))
                XCTAssertTrue(m.skipRestFromShortcut().text.hasPrefix("Rest skipped"))
            }
        }
        XCTAssertEqual(m.loggedSets, logged)
        XCTAssertTrue(m.logCurrentSetFromShortcut().text.hasPrefix("Every set"))
    }
    func testNoRoutineAndMissingWorkout() async throws {
        let m = try model(routine: false)
        XCTAssertTrue(m.startNextFromShortcut().text.hasPrefix("You have no routine"))
        XCTAssertEqual(m.startFromShortcut("x|y").text, "That workout is no longer in your routines.")
    }
    func testReferHoldsReadyMadeRoutine() async throws {
        let m = try model(routine: false)
        m.addRoutine(Routine(id: "c1", name: "Basics", goal: .general, coachId: .basics, days: [RoutineDay(id: "d", name: "A", exercises: [RoutineLogic.newExercise(m.exercise("barbell-bench-press")!)])]))
        m.updateProfile { $0.screening.symptoms = true }
        XCTAssertEqual(m.startNextFromShortcut().text, AppModel.referText)
        XCTAssertEqual(m.startFromShortcut("c1|d").text, AppModel.referText)
        XCTAssertNil(m.active)
        XCTAssertTrue(m.widgetSnapshot().held)
        XCTAssertNil(m.widgetSnapshot().next)
    }
    func testWorkoutSearch() async throws {
        let m = try model()
        XCTAssertEqual(m.shortcutWorkouts(matching: "full").map(\.id), ["r1|d1"])
        XCTAssertTrue(m.shortcutWorkouts(matching: "legs").isEmpty)
    }
    func testDeepLinks() async {
        XCTAssertEqual(DeepLink(URL(string: "platewise://today")!), .today)
        XCTAssertEqual(DeepLink(URL(string: "platewise://routine/abc-1")!), .routine("abc-1"))
        XCTAssertEqual(DeepLink(DeepLink.workout.url), .workout)
        for bad in ["https://today", "platewise://delete", "platewise://routine", "platewise://routine/a/b", "platewise://routine/a%20b", "platewise://today?start=1", "platewise://today/x"] {
            XCTAssertNil(DeepLink(URL(string: bad)!), bad)
        }
    }
}
