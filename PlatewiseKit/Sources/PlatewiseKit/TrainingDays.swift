import Foundation

/// One weekly reminder to schedule. Weekdays are numbered as Calendar does: 1 is Sunday, 7 is Saturday.
public struct TrainingReminder: Equatable, Sendable {
    /// Stable for each weekday, so scheduling again replaces the old one.
    public var id: String
    public var weekday: Int
    public var hour: Int
    public var minute: Int
    /// What a repeating calendar trigger matches. No time zone, so it follows the phone's clock.
    public var components: DateComponents { DateComponents(hour: hour, minute: minute, weekday: weekday) }
}

/// The days the lifter means to train, and when to remind them.
public enum TrainingDays {
    /// Minutes after midnight, until another time is picked.
    public static let defaultMinute = 18 * 60

    /// Valid weekdays, once each.
    public static func clean(_ days: [Int]?) -> [Int] { Set(days ?? []).filter { (1...7).contains($0) }.sorted() }
    /// All seven weekdays, starting with the calendar's first day of the week.
    public static func week(_ calendar: Calendar = .current) -> [Int] {
        (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
    }
    public static func name(_ weekday: Int, _ calendar: Calendar = .current) -> String {
        symbol(calendar.standaloneWeekdaySymbols, weekday)
    }
    /// "Mon, Wed, Fri", in the calendar's order.
    public static func summary(_ days: [Int]?, calendar: Calendar = .current) -> String {
        let chosen = Set(clean(days))
        if chosen.isEmpty { return "None" }
        if chosen.count == 7 { return "Every day" }
        return week(calendar).filter(chosen.contains).map { symbol(calendar.shortStandaloneWeekdaySymbols, $0) }.joined(separator: ", ")
    }
    private static func symbol(_ symbols: [String], _ weekday: Int) -> String {
        symbols.indices.contains(weekday - 1) ? symbols[weekday - 1] : ""
    }

    // MARK: Time of day
    public static func minute(_ profile: Profile?) -> Int { min(24 * 60 - 1, max(0, profile?.reminderMinute ?? defaultMinute)) }
    /// A date showing this time, for a time picker. The day is one without a clock change.
    public static func date(minute: Int, calendar: Calendar = .current) -> Date {
        let day = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 43_200))
        return calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day) ?? day
    }
    public static func minute(of date: Date, calendar: Calendar = .current) -> Int {
        calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
    }

    // MARK: Reminders
    public static func id(_ weekday: Int) -> String { "training-day-\(weekday)" }
    /// Every identifier this feature can use, and no others.
    public static let ids: [String] = (1...7).map { id($0) }
    /// What should be scheduled now. Nothing without a profile or with reminders off.
    public static func reminders(_ profile: Profile?) -> [TrainingReminder] {
        guard let profile, profile.trainingReminders == true else { return [] }
        let at = minute(profile)
        return clean(profile.trainingDays).map { TrainingReminder(id: id($0), weekday: $0, hour: at / 60, minute: at % 60) }
    }
    /// When the next reminder is due; nil when none will be sent.
    public static func nextReminder(_ profile: Profile?, after now: Date, calendar: Calendar = .current) -> Date? {
        reminders(profile).compactMap { calendar.nextDate(after: now, matching: $0.components, matchingPolicy: .nextTime) }.min()
    }

    // MARK: Next training day
    /// Whole days from today to the next training day, and its weekday. Today counts until a workout is done.
    public static func nextDay(_ days: [Int]?, now: Date, trainedToday: Bool, calendar: Calendar = .current) -> (away: Int, weekday: Int)? {
        let chosen = Set(clean(days))
        let today = calendar.startOfDay(for: now)
        for away in (trainedToday ? 1 : 0)...7 {
            guard let date = calendar.date(byAdding: .day, value: away, to: today) else { continue }
            let weekday = calendar.component(.weekday, from: date)
            if chosen.contains(weekday) { return (away, weekday) }
        }
        return nil
    }
    /// The line on Today; nil when no days are picked.
    public static func nextDayLine(_ days: [Int]?, now: Date, trainedToday: Bool, calendar: Calendar = .current) -> String? {
        guard let next = nextDay(days, now: now, trainedToday: trainedToday, calendar: calendar) else { return nil }
        switch next.away {
        case 0: return "Today is a training day."
        case 1: return "Next training day: tomorrow."
        case 7: return "Next training day: next \(name(next.weekday, calendar))."
        default: return "Next training day: \(name(next.weekday, calendar))."
        }
    }
}

public extension AppModel {
    func setTrainingDay(_ weekday: Int, on: Bool) {
        updateProfile { p in
            var days = Set(TrainingDays.clean(p.trainingDays))
            if on { days.insert(weekday) } else { days.remove(weekday) }
            p.trainingDays = TrainingDays.clean(Array(days))
        }
    }
    func setTrainingReminders(_ on: Bool) { updateProfile { $0.trainingReminders = on } }
    func setReminderTime(_ date: Date, calendar: Calendar = .current) {
        let minute = TrainingDays.minute(of: date, calendar: calendar)
        updateProfile { $0.reminderMinute = minute }
    }
    /// The line on Today; nil during a workout or when no days are picked.
    func nextTrainingDayLine(now: Date = Date(), calendar: Calendar = .current) -> String? {
        guard active == nil else { return nil }
        // Newest first, so only today's need looking at.
        let today = calendar.startOfDay(for: now).ms
        let trained = sessions.prefix { $0.startedAt >= today }.contains { calendar.isDate($0.startedAt.date, inSameDayAs: now) }
        return TrainingDays.nextDayLine(profile?.trainingDays, now: now, trainedToday: trained, calendar: calendar)
    }
}
