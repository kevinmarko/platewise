import XCTest
@testable import PlatewiseKit

final class TrainingDaysTests: XCTestCase {
    private func calendar(_ locale: String = "en_US", zone: String = "UTC", first: Int? = nil) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: locale); c.timeZone = TimeZone(identifier: zone)!
        if let first { c.firstWeekday = first }
        return c
    }
    /// 24 December 2026 is a Thursday (weekday 5).
    private func date(_ day: Int, _ hour: Int = 12, minute: Int = 0, month: Int = 12, _ c: Calendar) -> Date {
        c.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }
    private func profile(_ days: [Int]?, on: Bool? = true, minute: Int? = nil) -> Profile {
        var p = Profile(); p.trainingDays = days; p.trainingReminders = on; p.reminderMinute = minute; return p
    }

    func testWeekStartsOnTheCalendarsFirstDay() {
        XCTAssertEqual(TrainingDays.week(calendar(first: 1)), [1, 2, 3, 4, 5, 6, 7])
        XCTAssertEqual(TrainingDays.week(calendar(first: 2)), [2, 3, 4, 5, 6, 7, 1])
        XCTAssertEqual(TrainingDays.week(calendar(first: 7)), [7, 1, 2, 3, 4, 5, 6])
    }
    func testNamesAndSummary() {
        let c = calendar(first: 2)
        XCTAssertEqual(TrainingDays.name(1, c), "Sunday"); XCTAssertEqual(TrainingDays.name(7, c), "Saturday"); XCTAssertEqual(TrainingDays.name(8, c), "")
        XCTAssertEqual(TrainingDays.summary([1, 6, 2], calendar: c), "Mon, Fri, Sun")
        XCTAssertEqual(TrainingDays.summary([1, 6, 2], calendar: calendar(first: 1)), "Sun, Mon, Fri")
        XCTAssertEqual(TrainingDays.summary(nil, calendar: c), "None")
        XCTAssertEqual(TrainingDays.summary([1, 2, 3, 4, 5, 6, 7], calendar: c), "Every day")
    }
    func testNothingIsScheduledUnlessTurnedOn() {
        XCTAssertEqual(TrainingDays.reminders(nil), [])
        XCTAssertEqual(TrainingDays.reminders(Profile()), [], "off by default")
        XCTAssertEqual(TrainingDays.reminders(profile([2, 4], on: nil)), [])
        XCTAssertEqual(TrainingDays.reminders(profile([2, 4], on: false)), [])
        XCTAssertEqual(TrainingDays.reminders(profile(nil)), [])
        XCTAssertEqual(TrainingDays.reminders(profile([])), [])
    }
    func testOneReminderForEachDayWithStableIdentifiers() {
        let list = TrainingDays.reminders(profile([6, 2, 2, 0, 9], minute: 7 * 60 + 5))
        XCTAssertEqual(list.map(\.id), ["training-day-2", "training-day-6"])
        XCTAssertEqual(list[0].components, DateComponents(hour: 7, minute: 5, weekday: 2))
        XCTAssertEqual(TrainingDays.reminders(profile([6, 2], minute: 7 * 60 + 5)), list, "the same settings give the same requests")
        XCTAssertEqual(TrainingDays.ids.count, 7); XCTAssertEqual(Set(TrainingDays.ids).count, 7)
        XCTAssertFalse(TrainingDays.ids.contains("rest-over"), "rest alerts are left alone")
        XCTAssertTrue(list.allSatisfy { TrainingDays.ids.contains($0.id) })
        XCTAssertEqual(TrainingDays.reminders(profile([3])).first?.hour, 18)
        XCTAssertEqual(TrainingDays.reminders(profile([3], minute: 5000)).first?.components, DateComponents(hour: 23, minute: 59, weekday: 3))
    }
    func testNextReminder() {
        let c = calendar()
        let p = profile([5, 2], minute: 18 * 60) // Thursday and Monday
        XCTAssertEqual(TrainingDays.nextReminder(p, after: date(24, 12, c), calendar: c), date(24, 18, c))
        XCTAssertEqual(TrainingDays.nextReminder(p, after: date(24, 18, c), calendar: c), date(28, 18, c), "one that is due now has been sent")
        XCTAssertEqual(TrainingDays.nextReminder(p, after: date(29, 9, c), calendar: c), date(31, 18, c))
        XCTAssertNil(TrainingDays.nextReminder(profile([5], on: false), after: date(24, 12, c), calendar: c))
        XCTAssertNil(TrainingDays.nextReminder(profile([]), after: date(24, 12, c), calendar: c))
    }
    func testNextReminderKeepsTheClockTimeAcrossAClockChange() {
        let c = calendar(zone: "Europe/London")
        let p = profile([1], minute: 9 * 60) // Sundays; clocks go forward on 29 March 2026
        XCTAssertEqual(TrainingDays.nextReminder(p, after: date(22, 10, month: 3, c), calendar: c), date(29, 9, month: 3, c))
    }
    func testTimePickerRoundTrip() {
        for zone in ["UTC", "Europe/London", "America/Santiago", "Asia/Kathmandu", "Australia/Lord_Howe"] {
            let c = calendar(zone: zone)
            for m in [0, 1, 90, 150, 6 * 60 + 45, 18 * 60, 23 * 60 + 59] {
                XCTAssertEqual(TrainingDays.minute(of: TrainingDays.date(minute: m, calendar: c), calendar: c), m, "\(zone) \(m)")
            }
        }
    }
    func testNextTrainingDayLine() {
        let c = calendar()
        func line(_ days: [Int]?, trained: Bool = false, now: Date? = nil) -> String? {
            TrainingDays.nextDayLine(days, now: now ?? date(24, 23, c), trainedToday: trained, calendar: c)
        }
        XCTAssertNil(line(nil)); XCTAssertNil(line([]))
        XCTAssertEqual(line([5]), "Today is a training day.", "still today after the reminder time")
        XCTAssertEqual(line([5], trained: true), "Next training day: next Thursday.")
        XCTAssertEqual(line([5, 6], trained: true), "Next training day: tomorrow.")
        XCTAssertEqual(line([3, 2]), "Next training day: Monday.")
        XCTAssertEqual(line([4]), "Next training day: Wednesday.")
    }
    @MainActor private func model(_ url: URL) -> AppModel {
        let m = AppModel(storage: Storage(root: url)); m.saveProfile(Profile()); return m
    }
    func testChangesAreSavedAndReachTheSchedule() { MainActor.assumeIsolated {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pw-" + uid())
        let m = model(url); let c = calendar()
        var changes = 0; m.onDataChange = { changes += 1 }
        m.setTrainingDay(4, on: true); m.setTrainingDay(2, on: true); m.setTrainingDay(2, on: true)
        m.setTrainingReminders(true); m.setReminderTime(date(1, 6, minute: 30, c), calendar: c)
        XCTAssertEqual(changes, 5)
        XCTAssertEqual(m.profile?.trainingDays, [2, 4]); XCTAssertEqual(m.profile?.reminderMinute, 390)
        let again = AppModel(storage: Storage(root: url))
        XCTAssertEqual(TrainingDays.reminders(again.profile), TrainingDays.reminders(m.profile))
        m.setTrainingDay(4, on: false); XCTAssertEqual(TrainingDays.reminders(m.profile).map(\.weekday), [2])
        m.deleteEverything(); XCTAssertEqual(TrainingDays.reminders(m.profile), [])
    } }
    func testBackupCarriesTheSettingsAndOlderOnesTurnRemindersOff() throws { try MainActor.assumeIsolated {
        func folder() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent("pw-" + uid()) }
        let a = model(folder()); let plain = try a.exportBackup()
        XCTAssertFalse(String(decoding: plain, as: UTF8.self).contains("trainingDays"), "unset fields are left out")
        a.setTrainingDay(6, on: true); a.setTrainingReminders(true)
        let b = model(folder()); try b.importBackup(a.exportBackup())
        XCTAssertEqual(TrainingDays.reminders(b.profile), TrainingDays.reminders(a.profile))
        try b.importBackup(plain)
        XCTAssertEqual(TrainingDays.reminders(b.profile), [])
    } }
    func testTodayLineSkipsADayAlreadyTrainedAndHidesDuringAWorkout() { MainActor.assumeIsolated {
        let m = model(FileManager.default.temporaryDirectory.appendingPathComponent("pw-" + uid())); let c = calendar()
        let today = c.component(.weekday, from: Date())
        m.setTrainingDay(today, on: true)
        XCTAssertEqual(m.nextTrainingDayLine(calendar: c), "Today is a training day.")
        m.startEmpty()
        XCTAssertNil(m.nextTrainingDayLine(calendar: c))
        m.finishWorkout()
        XCTAssertEqual(m.nextTrainingDayLine(calendar: c), "Next training day: next \(TrainingDays.name(today, c)).")
    } }
}
