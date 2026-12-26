import XCTest
@testable import PlatewiseKit

final class MeasurementTests: XCTestCase {
    private func folder() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent("pw-" + uid()) }
    @MainActor private func model(_ url: URL) -> AppModel {
        let m = AppModel(storage: Storage(root: url)); m.saveProfile(Profile()); return m
    }
    private var utc: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    private func date(_ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        utc.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }
    private func entry(_ month: Int, _ day: Int, _ value: Double, hour: Int = 12, kind: MeasurementKind = .waist) -> BodyMeasurement {
        BodyMeasurement(at: date(month, day, hour).ms, kind: kind, value: value)
    }
    private func dayText(_ d: Date) -> String { "\(utc.component(.day, from: d))/\(utc.component(.month, from: d))" }
    private func tables(_ data: Data) throws -> [String: Any] {
        let top = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try XCTUnwrap(top["data"] as? [String: Any])
    }
    private let oldKeys: Set<String> = ["profile", "routines", "sessions", "customExercises", "bodyMetrics"]

    func testKindsAndSavedNames() {
        XCTAssertEqual(MeasurementKind.allCases.map(\.rawValue), ["waist", "chest", "hips", "upper-arm", "thigh", "calf", "shoulders", "neck", "body-fat"])
        XCTAssertEqual(MeasurementKind.allCases.filter(\.isPercent), [.bodyFat])
        XCTAssertEqual(MeasurementKind.upperArm.label, "Upper Arm")
    }
    func testUnitsFollowTheWeightSetting() throws {
        XCTAssertEqual(try XCTUnwrap(BodyMeasurements.value(typed: "32.25", .waist, .lb)), 81.915, accuracy: 1e-9)
        XCTAssertEqual(BodyMeasurements.value(typed: " 82,5 ", .waist, .kg), 82.5)
        XCTAssertEqual(BodyMeasurements.value(typed: "18.5", .bodyFat, .lb), 18.5, "a percentage is never converted")
        for typed in ["32", "32.25", "32.5", "14.75", "0.5"] {
            let cm = try XCTUnwrap(BodyMeasurements.value(typed: typed, .neck, .lb))
            XCTAssertEqual(numText(BodyMeasurements.shown(cm, .neck, .lb)), typed, "what was typed comes back")
        }
        XCTAssertEqual(BodyMeasurements.text(81.28, .waist, .lb), "32 in")
        XCTAssertEqual(BodyMeasurements.text(81.28, .waist, .kg), "81.3 cm")
        XCTAssertEqual(BodyMeasurements.text(81.28, .waist, .lb, spoken: true), "32 inches")
        XCTAssertEqual(BodyMeasurements.text(18.5, .bodyFat, .kg), "18.5%")
        XCTAssertEqual(BodyMeasurements.text(18.5, .bodyFat, .kg, spoken: true), "18.5 percent")
    }
    func testTypingSlipsAreRefused() {
        for bad in ["", "abc", "0", "-3", "nan", "inf", "1.2.3"] { XCTAssertNil(BodyMeasurements.value(typed: bad, .waist, .kg), bad) }
        XCTAssertNil(BodyMeasurements.value(typed: "600", .waist, .kg)); XCTAssertNil(BodyMeasurements.value(typed: "200", .waist, .lb))
        XCTAssertNil(BodyMeasurements.value(typed: "100", .bodyFat, .lb))
        MainActor.assumeIsolated {
            let m = model(folder())
            XCTAssertNil(m.addBodyMeasurement(.bodyFat, 120)); XCTAssertNil(m.addBodyMeasurement(.waist, .nan))
            XCTAssertEqual(m.bodyMeasurements, [])
        }
    }
    func testChangeSinceFirst() {
        XCTAssertNil(BodyMeasurements.changeSinceFirst([], .kg))
        XCTAssertNil(BodyMeasurements.changeSinceFirst([entry(1, 1, 80)], .kg))
        let list = [entry(1, 1, 80), entry(6, 1, 90), entry(12, 1, 78.5)]
        XCTAssertEqual(BodyMeasurements.changeSinceFirst(list, .kg), MeasurementChange(amount: -1.5, since: list[0].at))
        XCTAssertEqual(BodyMeasurements.changeSinceFirst(list, .lb)?.amount, -0.6, "30.9 in less 31.5 in, as shown")
    }
    func testChangeSinceThirtyDaysAgo() {
        let now = date(12, 24, 9) // 30 days before is 24 November
        func change(_ list: [BodyMeasurement]) -> MeasurementChange? {
            BodyMeasurements.change(overDays: 30, list, .kg, now: now, calendar: utc)
        }
        XCTAssertNil(change([]))
        XCTAssertNil(change([entry(12, 1, 80), entry(12, 20, 81)]), "nothing that old yet")
        XCTAssertNil(change([entry(10, 1, 80), entry(11, 1, 81)]), "nothing newer than it")
        let list = [entry(10, 1, 70), entry(11, 10, 80), entry(11, 24, 82, hour: 23), entry(11, 25, 85, hour: 0), entry(12, 24, 81)]
        XCTAssertEqual(change(list), MeasurementChange(amount: -1, since: list[2].at), "the last one on or before that day, whatever the hour")
    }
    func testChangeSentencesAreNeutral() {
        let now = date(12, 24)
        func lines(_ list: [BodyMeasurement], _ unit: WeightUnit = .kg, spoken: Bool = false) -> [String] {
            BodyMeasurements.changeLines(list, unit, spoken: spoken, now: now, calendar: utc) { self.dayText($0) }
        }
        XCTAssertEqual(lines([]), [])
        XCTAssertEqual(lines([entry(1, 3, 80)]), ["Add another entry to see the change."])
        XCTAssertEqual(lines([entry(1, 3, 80), entry(11, 20, 83), entry(12, 24, 82)]),
                       ["Since your first entry on 3/1: up 2 cm.", "Since 30 days ago, from 20/11: down 1 cm."])
        XCTAssertEqual(lines([entry(12, 1, 80), entry(12, 24, 80)]),
                       ["Since your first entry on 1/12: no change.", "No 30-day change to show yet."])
        XCTAssertEqual(lines([entry(12, 1, 20, kind: .bodyFat), entry(12, 24, 19, kind: .bodyFat)]).first, "Since your first entry on 1/12: down 1 point.")
        XCTAssertEqual(BodyMeasurements.amountText(1.5, .bodyFat, .lb), "up 1.5 points")
        XCTAssertEqual(lines([entry(12, 1, 80), entry(12, 24, 82.54)], .lb, spoken: true).first, "Since your first entry on 1/12: up 1 inches.")
    }
    func testAddingDeletingAndRelaunch() { MainActor.assumeIsolated {
        let url = folder(); let m = model(url)
        let later = m.addBodyMeasurement(.waist, 82, at: 3000)!
        let chest = m.addBodyMeasurement(.chest, 100, at: 2000)!
        let earlier = m.addBodyMeasurement(.waist, 80, at: 1000)!
        XCTAssertEqual(m.bodyMeasurements, [earlier, chest, later], "oldest first")
        XCTAssertEqual(m.measurements(.waist), [earlier, later]); XCTAssertEqual(m.latestMeasurement(.waist), later); XCTAssertNil(m.latestMeasurement(.neck))
        m.deleteBodyMeasurement(earlier.id); XCTAssertEqual(m.measurements(.waist), [later])
        m.restoreBodyMeasurement(earlier); m.restoreBodyMeasurement(earlier)
        XCTAssertEqual(m.bodyMeasurements, [earlier, chest, later])
        XCTAssertEqual(AppModel(storage: Storage(root: url)).bodyMeasurements, m.bodyMeasurements)
        XCTAssertEqual(m.bodyMetrics, [], "body weight is kept separately")
        m.deleteEverything()
        XCTAssertEqual(m.bodyMeasurements, []); XCTAssertEqual(AppModel(storage: Storage(root: url)).bodyMeasurements, [])
    } }
    func testBackupRoundTrip() throws { try MainActor.assumeIsolated {
        let a = model(folder()); a.addBodyMetric(80, at: 500)
        for (i, kind) in MeasurementKind.allCases.enumerated() { a.addBodyMeasurement(kind, 30 + Double(i) + 0.125, at: Double(1000 * (i + 1))) }
        let data = try a.exportBackup()
        XCTAssertEqual(Set(try tables(data).keys), oldKeys.union(["bodyMeasurements"]))
        let url = folder(); let b = model(url); b.addBodyMeasurement(.neck, 40)
        try b.importBackup(data)
        XCTAssertEqual(b.bodyMeasurements, a.bodyMeasurements, "everything, replacing what was there")
        XCTAssertEqual(b.bodyMetrics, a.bodyMetrics)
        XCTAssertEqual(AppModel(storage: Storage(root: url)).bodyMeasurements, a.bodyMeasurements, "and saved")
    } }
    func testWithoutMeasurementsTheBackupIsShapedAsBefore() throws { try MainActor.assumeIsolated {
        let m = model(folder()); m.addBodyMetric(80)
        let data = try m.exportBackup()
        XCTAssertEqual(Set(try tables(data).keys), oldKeys)
        let metrics = try XCTUnwrap(tables(data)["bodyMetrics"] as? [[String: Any]])
        XCTAssertEqual(Set(metrics[0].keys), ["id", "at", "weightKg"], "body weight entries are unchanged")
    } }
    func testOlderAndWebBackupsStillOpen() throws { try MainActor.assumeIsolated {
        let old = #"{"app":"platewise","version":1,"data":{"profile":[PROFILE],"routines":[],"sessions":[],"customExercises":[],"bodyMetrics":[{"id":"w","at":1,"weightKg":80}]}}"#
            .replacingOccurrences(of: "PROFILE", with: String(decoding: try JSONEncoder().encode(Profile()), as: UTF8.self))
        let url = folder(); let m = model(url); m.addBodyMeasurement(.waist, 80)
        try m.importBackup(Data(old.utf8))
        XCTAssertEqual(m.bodyMetrics.map(\.weightKg), [80])
        XCTAssertEqual(m.bodyMeasurements, [], "a restore replaces everything")
        XCTAssertEqual(AppModel(storage: Storage(root: url)).bodyMeasurements, [])
        let web = try XCTUnwrap(Bundle.module.url(forResource: "web-backup", withExtension: "json", subdirectory: "Goldens"))
        try m.importBackup(Data(contentsOf: web))
        XCTAssertEqual(m.bodyMeasurements, [])
    } }
    func testADamagedBackupChangesNothing() throws { try MainActor.assumeIsolated {
        let m = model(folder()); m.addBodyMeasurement(.hips, 95)
        let good = String(decoding: try m.exportBackup(), as: UTF8.self)
        let bad = good.replacingOccurrences(of: "\"hips\"", with: "\"elbow\"")
        XCTAssertNotEqual(good, bad)
        XCTAssertThrowsError(try m.importBackup(Data(bad.utf8)))
        XCTAssertEqual(m.measurements(.hips).map(\.value), [95])
    } }
}
