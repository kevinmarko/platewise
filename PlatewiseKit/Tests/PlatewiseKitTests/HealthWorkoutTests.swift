import XCTest
@testable import PlatewiseKit

final class HealthWorkoutTests: XCTestCase {
    private let app = "com.example.platewise"

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }
    private func date(_ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }
    private func workout(_ id: String, activity: UInt = 37, start: Date? = nil, duration: Double = 1800, meters: Double? = nil, kcal: Double? = nil,
                         sourceID: String = "com.other.app", brand: String? = nil, externalID: String? = nil) -> ExternalWorkout {
        ExternalWorkout(id: id, activity: activity, start: start ?? date(12, 1), duration: duration, meters: meters, activeKcal: kcal,
                        source: "Other", sourceID: sourceID, brand: brand, externalID: externalID)
    }

    func testPlatewiseWorkoutsAreLeftOut() {
        let all = [
            workout("phone", sourceID: app),
            workout("watch", sourceID: app + ".watchkitapp"),
            workout("brand", sourceID: "com.example.oldprefix", brand: "Platewise"),
            workout("session", externalID: "s1"),
            workout("apple", sourceID: "com.apple.health.1234"),
            workout("lookalike", sourceID: app + "pro", brand: "Other", externalID: "elsewhere"),
        ]
        XCTAssertEqual(ExternalWorkout.others(all, appID: app, sessionIDs: ["s1"]).map(\.id), ["apple", "lookalike"])
    }

    func testUnknownAppIDStillUsesMetadata() {
        let all = [workout("a"), workout("b", brand: "Platewise")]
        XCTAssertEqual(ExternalWorkout.others(all, appID: "", sessionIDs: []).map(\.id), ["a"])
    }

    func testTitles() {
        XCTAssertEqual(workout("a", activity: 37).title, "Running")
        XCTAssertEqual(workout("a", activity: 13).title, "Cycling")
        XCTAssertEqual(workout("a", activity: 50).title, "Strength training")
        XCTAssertEqual(workout("a", activity: 63).title, "High-intensity interval training")
        XCTAssertEqual(workout("a", activity: 82).title, "Multisport")
        XCTAssertEqual(workout("a", activity: 3000).title, "Workout")
        XCTAssertEqual(workout("a", activity: 999).title, "Workout")
    }

    func testDuration() {
        XCTAssertEqual(workout("a", duration: 0).durationText, "0 min")
        XCTAssertEqual(workout("a", duration: 20).durationText, "1 min")
        XCTAssertEqual(workout("a", duration: 1800).durationText, "30 min")
        XCTAssertEqual(workout("a", duration: 3900).durationText, "1 h 5 min")
    }

    func testDistanceAndEnergy() {
        let run = workout("a", meters: 5000, kcal: 320.4)
        XCTAssertEqual(run.detail(miles: false), "30 min, 5 km, 320 active kcal")
        XCTAssertEqual(run.detail(miles: true), "30 min, 3.11 mi, 320 active kcal")
        let swim = workout("s", activity: 46, meters: 1500)
        XCTAssertEqual(swim.distanceText(miles: false), "1500 m")
        XCTAssertEqual(swim.distanceText(miles: true), "1640 yd")
        let bare = workout("b", meters: 0, kcal: 0)
        XCTAssertNil(bare.distanceText(miles: true))
        XCTAssertNil(bare.energyText)
        XCTAssertEqual(bare.detail(miles: true), "30 min")
    }

    func testTimelineMergesNewestFirstByMonth() {
        let health = [workout("h1", start: date(12, 3, 9)), workout("h2", start: date(10, 20)), workout("h3", start: date(12, 3, 7))]
        let t = HistoryTimeline(logged: [(id: "s2", start: date(12, 3, 8)), (id: "s1", start: date(11, 30))], health: health, calendar: calendar)
        XCTAssertEqual(t.months.map(\.id), [date(12, 1, 0), date(11, 1, 0), date(10, 1, 0)])
        XCTAssertEqual(t.months[0].entries.map(\.id), ["health-h1", "logged-s2", "health-h3"])
        XCTAssertEqual(t.months.map(\.healthCount), [2, 0, 1])
        XCTAssertEqual(t.healthByDay[date(12, 3, 0)]?.map(\.id), ["h3", "h1"])
        XCTAssertNil(t.healthByDay[date(11, 30, 0)])
    }

    func testTimelineWithoutHealthKeepsLoggedOrder() {
        let t = HistoryTimeline(logged: [(id: "b", start: date(12, 5)), (id: "a", start: date(12, 2))], health: [], calendar: calendar)
        XCTAssertEqual(t.months.count, 1)
        XCTAssertEqual(t.months[0].entries.map(\.id), ["logged-b", "logged-a"])
        XCTAssertTrue(t.healthByDay.isEmpty)
    }

    func testSettingIsOptionalInSavedProfiles() throws {
        var p = Profile()
        XCTAssertNil(p.showHealthWorkouts)
        var data = try JSONEncoder().encode(p)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("showHealthWorkouts"))
        XCTAssertNil(try JSONDecoder().decode(Profile.self, from: data).showHealthWorkouts)
        p.showHealthWorkouts = true
        data = try JSONEncoder().encode(p)
        XCTAssertEqual(try JSONDecoder().decode(Profile.self, from: data).showHealthWorkouts, true)
    }
}
