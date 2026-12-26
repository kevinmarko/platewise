import Foundation

/// A workout read from Apple Health. It is only shown in History: never saved, backed up or counted in records and charts.
public struct ExternalWorkout: Hashable, Identifiable, Sendable {
    public var id: String
    /// The raw value of HKWorkoutActivityType.
    public var activity: UInt
    public var start: Date
    /// Seconds, without pauses.
    public var duration: Double
    public var meters: Double?
    public var activeKcal: Double?
    /// The app or Apple Watch that recorded it, as Health names it.
    public var source: String
    public var sourceID: String
    /// Workout brand name and external id from the metadata, when the source wrote them.
    public var brand: String?
    public var externalID: String?

    public init(id: String, activity: UInt, start: Date, duration: Double, meters: Double? = nil, activeKcal: Double? = nil,
                source: String, sourceID: String, brand: String? = nil, externalID: String? = nil) {
        self.id = id; self.activity = activity; self.start = start; self.duration = duration; self.meters = meters; self.activeKcal = activeKcal
        self.source = source; self.sourceID = sourceID; self.brand = brand; self.externalID = externalID
    }

    /// Saved by Platewise on the iPhone or the Watch, so History already has it (or the lifter deleted it here).
    public func isFromPlatewise(appID: String, sessionIDs: Set<String>) -> Bool {
        // The Watch app's id starts with the iPhone app's.
        if !appID.isEmpty, sourceID == appID || sourceID.hasPrefix(appID + ".") { return true }
        if brand == "Platewise" { return true }
        if let externalID, sessionIDs.contains(externalID) { return true }
        return false
    }
    public static func others(_ all: [ExternalWorkout], appID: String, sessionIDs: Set<String>) -> [ExternalWorkout] {
        all.filter { !$0.isFromPlatewise(appID: appID, sessionIDs: sessionIDs) }
    }

    public var title: String { Self.titles[activity] ?? "Workout" }

    public var durationText: String {
        let minutes = max(duration > 0 ? 1 : 0, Int((duration / 60).rounded()))
        return minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
    }
    /// Swims in meters or yards, everything else in kilometers or miles.
    public func distanceText(miles: Bool) -> String? {
        guard let meters, meters > 0 else { return nil }
        if activity == 46 { return miles ? "\(Int((meters / 0.9144).rounded())) yd" : "\(Int(meters.rounded())) m" }
        return miles ? "\(numText(meters / 1609.344)) mi" : "\(numText(meters / 1000)) km"
    }
    public var energyText: String? {
        guard let activeKcal, activeKcal >= 0.5 else { return nil }
        return "\(Int(activeKcal.rounded())) active kcal"
    }
    /// Duration, then distance and active energy when Health has them.
    public func detail(miles: Bool) -> String {
        [durationText, distanceText(miles: miles), energyText].compactMap { $0 }.joined(separator: ", ")
    }

    private static let titles: [UInt: String] = [
        1: "American football", 2: "Archery", 3: "Australian football", 4: "Badminton", 5: "Baseball", 6: "Basketball", 7: "Bowling", 8: "Boxing",
        9: "Climbing", 10: "Cricket", 11: "Cross training", 12: "Curling", 13: "Cycling", 14: "Dance", 15: "Dance", 16: "Elliptical",
        17: "Equestrian sports", 18: "Fencing", 19: "Fishing", 20: "Functional strength training", 21: "Golf", 22: "Gymnastics", 23: "Handball",
        24: "Hiking", 25: "Hockey", 26: "Hunting", 27: "Lacrosse", 28: "Martial arts", 29: "Mind and body", 30: "Mixed cardio", 31: "Paddle sports",
        32: "Play", 33: "Preparation and recovery", 34: "Racquetball", 35: "Rowing", 36: "Rugby", 37: "Running", 38: "Sailing", 39: "Skating",
        40: "Snow sports", 41: "Soccer", 42: "Softball", 43: "Squash", 44: "Stair climbing", 45: "Surfing", 46: "Swimming", 47: "Table tennis",
        48: "Tennis", 49: "Track and field", 50: "Strength training", 51: "Volleyball", 52: "Walking", 53: "Water fitness", 54: "Water polo",
        55: "Water sports", 56: "Wrestling", 57: "Yoga", 58: "Barre", 59: "Core training", 60: "Cross-country skiing", 61: "Downhill skiing",
        62: "Flexibility", 63: "High-intensity interval training", 64: "Jump rope", 65: "Kickboxing", 66: "Pilates", 67: "Snowboarding",
        68: "Stairs", 69: "Step training", 70: "Wheelchair walk", 71: "Wheelchair run", 72: "Tai chi", 73: "Mixed cardio", 74: "Hand cycling",
        75: "Disc sports", 76: "Fitness gaming", 77: "Cardio dance", 78: "Social dance", 79: "Pickleball", 80: "Cooldown",
        82: "Multisport", 83: "Transition", 84: "Underwater diving",
    ]
}

/// History's list and calendar with both kinds of workout.
public struct HistoryTimeline: Sendable {
    public enum Entry: Hashable, Identifiable, Sendable {
        /// A workout logged in Platewise, by session id.
        case logged(id: String, start: Date)
        case health(ExternalWorkout)

        public var start: Date {
            switch self {
            case .logged(_, let start): start
            case .health(let w): w.start
            }
        }
        public var id: String {
            switch self {
            case .logged(let id, _): "logged-\(id)"
            case .health(let w): "health-\(w.id)"
            }
        }
    }
    public struct Month: Identifiable, Sendable {
        /// The first moment of the month.
        public var id: Date
        /// Newest first.
        public var entries: [Entry]
        public var healthCount: Int { entries.reduce(0) { if case .health = $1 { $0 + 1 } else { $0 } } }
    }
    /// Newest first.
    public var months: [Month] = []
    /// Only the Health workouts, keyed by the start of the day, earliest first.
    public var healthByDay: [Date: [ExternalWorkout]] = [:]

    public init() {}

    public init(logged: [(id: String, start: Date)], health: [ExternalWorkout], calendar: Calendar = .current) {
        let all = logged.map { Entry.logged(id: $0.id, start: $0.start) } + health.map { Entry.health($0) }
        for entry in all.sorted(by: { $0.start > $1.start }) {
            let month = calendar.dateInterval(of: .month, for: entry.start)?.start ?? calendar.startOfDay(for: entry.start)
            if months.last?.id == month { months[months.count - 1].entries.append(entry) }
            else { months.append(Month(id: month, entries: [entry])) }
        }
        for w in health.sorted(by: { $0.start < $1.start }) {
            healthByDay[calendar.startOfDay(for: w.start), default: []].append(w)
        }
    }
}
