import Foundation

// Heart rate zones.
//
// Only the Watch measures, so only the Watch counts time. While a workout is going the count lives in a file on the Watch and not in the workout,
// which would otherwise be sent to the iPhone at every reading. When the workout ends, on either device, the Watch puts the result into it (see rule 11 in LiveLink).

/// Five equal steps from half of the maximum heart rate upwards.
public enum HeartZone: Int, CaseIterable, Hashable, Sendable {
    case one = 1, two, three, four, five

    /// nil below half of the maximum.
    public init?(bpm: Int, max: Int) {
        guard bpm > 0, max > 0, let z = Self.allCases.last(where: { bpm >= $0.lowest(max: max) }) else { return nil }
        self = z
    }
    public var name: String { switch self { case .one: "Very light"; case .two: "Light"; case .three: "Moderate"; case .four: "Hard"; case .five: "Very hard" } }
    /// "Zone 3"
    public var short: String { "Zone \(rawValue)" }
    /// "Zone 3, moderate"
    public var label: String { "\(short), \(name.lowercased())" }
    public static let belowLabel = "Below zone 1"
    /// First whole beat per minute that counts.
    public func lowest(max: Int) -> Int { (max * (40 + rawValue * 10) + 99) / 100 }
    /// "111 to 129", or "167 and up" for the last one.
    public func rangeText(max: Int) -> String {
        guard let next = HeartZone(rawValue: rawValue + 1) else { return "\(lowest(max: max)) and up" }
        return "\(lowest(max: max)) to \(next.lowest(max: max) - 1)"
    }
}

/// How the maximum heart rate is set. Missing in Profile means zones are off.
public struct HeartMax: Codable, Hashable, Sendable {
    public static let ages = 10...100, limits = 100...240
    /// Used when there is no maximum of one's own.
    public var age: Int?
    public var own: Int?
    public init(age: Int? = nil, own: Int? = nil) { self.age = age; self.own = own }
    /// nil when nothing usable was entered.
    public var bpm: Int? {
        if let own { return Self.limits.contains(own) ? own : nil }
        return age.flatMap { Self.ages.contains($0) ? Self.estimate(age: $0) : nil }
    }
    /// The common rule of thumb.
    public static func estimate(age: Int) -> Int { 220 - age }
}
public extension Profile { var maxHeartRate: Int? { heartMax?.bpm } }

/// Time in each zone of one finished workout, in whole seconds. Only time with readings is in it.
public struct HeartZoneTime: Codable, Hashable, Sendable {
    /// The maximum heart rate in use at the time.
    public var max: Int
    /// Zone 1 first.
    public var seconds: [Int]
    public var below: Int
    public init(max: Int, seconds: [Int], below: Int = 0) { self.max = max; self.seconds = seconds; self.below = below }
    public subscript(_ z: HeartZone) -> Int { seconds.indices.contains(z.rawValue - 1) ? seconds[z.rawValue - 1] : 0 }
    public var total: Int { below + seconds.reduce(0, +) }
    public var isEmpty: Bool { total <= 0 }
}

/// The running count of one workout. It keeps when each stretch was, so time after the real end can be left out:
/// the workout may have been finished on the iPhone while the Watch was out of reach.
struct HeartTally: Codable, Equatable, Sendable {
    /// Zone 0 is below zone 1.
    struct Stretch: Codable, Equatable, Sendable { var zone: Int, from: Millis, to: Millis }
    /// A longer silence between two readings is not counted. The Watch reads about every five seconds during a workout.
    static let gap: Millis = 30_000

    var id: String
    var startedAt: Millis
    /// Stays the same for the whole workout.
    var max: Int
    var stretches: [Stretch] = []
    /// The latest reading; nil after a pause.
    var last: Millis?
    var lastZone = 0

    init(id: String, startedAt: Millis, max: Int) { self.id = id; self.startedAt = startedAt; self.max = max }

    /// The time between two readings goes to the zone of the first one. False when the reading was not new.
    @discardableResult mutating func add(_ bpm: Int, at t: Millis) -> Bool {
        guard (20...300).contains(bpm), t.isFinite else { return false }
        if let last {
            // The same reading again or a late one. Much older means that the clock was set back.
            if t <= last && last - t <= Self.gap { return false }
            if t > last && t - last <= Self.gap { count(from: last, to: t) }
        }
        last = t; lastZone = HeartZone(bpm: bpm, max: max)?.rawValue ?? 0
        return true
    }
    /// Nothing counts until there are two new readings.
    mutating func pause() { last = nil }
    private mutating func count(from: Millis, to: Millis) {
        if let k = stretches.indices.last, stretches[k].zone == lastZone, stretches[k].to == from { stretches[k].to = to }
        else { stretches.append(Stretch(zone: lastZone, from: from, to: to)) }
    }
    /// nil when nothing was measured in that time.
    func time(until end: Millis) -> HeartZoneTime? {
        var ms = [Double](repeating: 0, count: 6)
        for s in stretches where ms.indices.contains(s.zone) { ms[s.zone] += Swift.max(0, min(s.to, end) - Swift.max(s.from, startedAt)) }
        let whole = ms.map { Int(($0 / 1000).rounded()) }
        let out = HeartZoneTime(max: max, seconds: Array(whole.dropFirst()), below: whole[0])
        return out.isEmpty ? nil : out
    }
}

/// Watch only: counts the readings of the workout in progress and hands the result to AppModel and LiveLink when it ends.
@MainActor public final class HeartZoneRecorder {
    private let model: AppModel
    private let file: URL
    /// Kept for a while after the end: the iPhone may finish, or bring back, a workout the Watch had already left.
    private(set) var tallies: [HeartTally]
    private var savedAt: Millis = 0
    private static let keep = 5

    public init(model: AppModel) {
        self.model = model
        file = model.storage.url("heart")
        tallies = model.storage.load([HeartTally].self, from: file) ?? []
        model.heartZones = { [weak self] s in self?.time(for: s) }
    }
    /// `at` is when it was measured. Ignored while zones are off or nothing is in progress.
    public func add(_ bpm: Int, at: Date) {
        guard let s = model.active else { return }
        let t = at.ms
        let i: Int
        if let k = tallies.firstIndex(where: { $0.id == s.id }) { i = k } else {
            guard let max = model.profile?.maxHeartRate else { return }
            tallies = tallies.suffix(Self.keep - 1) + [HeartTally(id: s.id, startedAt: s.startedAt, max: max)]
            i = tallies.count - 1
        }
        // A crash loses less than the longest gap that is still counted, so nothing at all if the app is back at once.
        if tallies[i].add(bpm, at: t), abs(t - savedAt) >= HeartTally.gap / 2 { save(t) }
    }
    /// The recording was paused or stopped.
    public func pause() {
        guard let id = model.active?.id, let i = tallies.firstIndex(where: { $0.id == id }), tallies[i].last != nil else { return }
        tallies[i].pause(); save(nowMs())
    }
    /// "Delete everything", with the same time as AppModel.wipe(from:). Call it after that.
    public func wipe(from at: Millis) { tallies.removeAll { $0.startedAt <= at }; save(nowMs()) }

    /// nil when this Watch has nothing to add. A workout whose start was changed in the history does not match its readings any more.
    private func time(for s: Session) -> HeartZoneTime? {
        guard let t = tallies.first(where: { $0.id == s.id }), t.startedAt == s.startedAt else { return nil }
        return t.time(until: s.endedAt ?? nowMs())
    }
    private func save(_ now: Millis) { savedAt = now; try? model.storage.save(tallies, to: file) }
}

/// "Heart rate 142. Zone 3, moderate", for VoiceOver. Without a maximum only the number.
public func heartRateSpoken(_ bpm: Int, max: Int?) -> String {
    guard let max else { return "Heart rate \(bpm)" }
    return "Heart rate \(bpm). \(HeartZone(bpm: bpm, max: max)?.label ?? HeartZone.belowLabel)"
}
/// "1 hour 2 minutes", "12 minutes 5 seconds" or "40 seconds".
public func spokenTime(_ seconds: Int) -> String {
    let s = Swift.max(0, seconds), h = s / 3600, m = s % 3600 / 60, rest = s % 60
    var parts: [String] = []
    if h > 0 { parts.append(plural(h, "hour")) }
    if m > 0 { parts.append(plural(m, "minute")) }
    if h == 0 && (rest > 0 || m == 0) { parts.append(plural(rest, "second")) }
    return parts.joined(separator: " ")
}
