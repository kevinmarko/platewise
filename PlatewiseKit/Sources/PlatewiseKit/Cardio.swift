import Foundation

// Cardio: runs, rides, rows and the like, logged with a time and, if you like, a distance.
//
// HOW IT IS STORED
// A cardio exercise is a timed exercise (`measure == .seconds`, seconds in `SetLog.reps`) with `Exercise.cardio` set. The distance is
// `SetLog.distanceM`, in metres. Both fields are optional, and there is no new enum case, because an older app version, an older Watch app and
// the web app refuse a whole file or message when they meet a case they do not know. They read cardio as a timed exercise and skip the distance.
//
// WHAT IT MUST NOT TOUCH
// Weekly sets per muscle, recovery, planned sets, one-rep max, total weight, weight suggestions and made routines all leave cardio out
// (Coach.credit, totals, prescribe, buildPlan). A cardio workout still counts as a workout for the weekly goal.

public extension Exercise {
    var isCardio: Bool { cardio == true }
    /// Reps, seconds of holding and minutes of cardio are not interchangeable: a target does not carry over between them.
    func countsLike(_ other: Exercise) -> Bool { measure == other.measure && isCardio == other.isCardio }
}

/// The unit a distance is shown and typed in.
public enum DistanceUnit: String, Sendable {
    case mi, km, m
    public var meters: Double { switch self { case .mi: 1609.344; case .km: 1000; case .m: 1 } }
    /// Step for the plus and minus buttons.
    public var step: Double { self == .m ? 100 : 0.1 }
    public var spoken: String { switch self { case .mi: "miles"; case .km: "kilometers"; case .m: "meters" } }
}

/// What kind of cardio, for the entry in Health and the way speed is shown.
public enum CardioKind: Sendable, Equatable { case run, walk, bike, row, ski, elliptical, stairs, jumpRope, other }

public enum Cardio {
    public static let defaultSeconds = 20 * 60
    public static let defaultRest = 60
    /// Six hours, for typed routines and the steppers.
    public static let maxSeconds = 6 * 3600
    static let maxMeters = 1_000_000.0

    // MARK: Kinds

    /// The kind of cardio a name means, or nil. Strength exercises with a similar name (walking lunge, seated row) are not cardio.
    static func kind(named name: String) -> CardioKind? {
        let n = Coach.NameText(name)
        func word(_ w: String) -> Bool { n.has(w, start: true, end: true) }
        if n.hasAny(["lunge", "farmer", "carry", "squat", "press", "plank", "crunch", "sled", "lateral", "monster"]) { return nil }
        if n.hasAny(["jump rope", "rope jump", "jumping rope", "skipping"]) { return .jumpRope }
        if n.hasAny(["elliptical", "cross trainer"]) { return .elliptical }
        if n.has("stair", start: true) || n.has("step mill") { return .stairs }
        if n.has("cycling", start: true) || n.has("spinning", start: true) || word("bike") || word("biking") { return .bike }
        if n.hasAny(["ski erg", "skierg", "ski machine"]) { return .ski }
        if !n.hasAny(["barbell", "dumbbell", "cable"]), word("rower") || word("rowing") || (word("row") && word("erg")) { return .row }
        if word("walk") || word("walking") || n.has("hiking", start: true) || word("hike") { return .walk }
        if word("run") || word("running") || word("jog") || word("jogging") || word("treadmill") { return .run }
        return nil
    }
    /// Your own cardio exercises have only a name to go by.
    public static func kind(_ ex: Exercise) -> CardioKind { kind(named: ex.name) ?? .other }

    // MARK: Distance

    /// Miles with pounds, kilometers with kilograms. Rowing and ski machines count meters everywhere.
    public static func distanceUnit(_ ex: Exercise?, _ unit: WeightUnit) -> DistanceUnit {
        if let ex, [.row, .ski].contains(kind(ex)) { return .m }
        return unit == .lb ? .mi : .km
    }
    /// Skipping rope and climbing stairs do not go anywhere.
    public static func hasDistance(_ ex: Exercise) -> Bool { ![.jumpRope, .stairs].contains(kind(ex)) }
    /// nil for no distance, and for numbers that cannot be one.
    static func clean(_ meters: Double?) -> Double? { meters.flatMap { $0.isFinite && $0 > 0 && $0 <= maxMeters ? $0 : nil } }
    public static func fromMeters(_ meters: Double, _ unit: DistanceUnit) -> Double {
        unit == .m ? jsRound(meters) : jsRound(meters / unit.meters * 100) / 100
    }
    public static func distanceText(_ meters: Double, _ unit: DistanceUnit) -> String { "\(numText(fromMeters(meters, unit))) \(unit.rawValue)" }

    // MARK: Pace

    /// "9:40 /mi" on foot, "2:05 /500 m" on a rower, "15.2 mph" on a bike. nil without a distance or a time.
    public static func paceText(seconds: Int, meters: Double?, _ ex: Exercise?, _ unit: WeightUnit) -> String? {
        pace(seconds, meters, ex, unit).map { $0.text }
    }
    private static func pace(_ seconds: Int, _ meters: Double?, _ ex: Exercise?, _ unit: WeightUnit) -> (text: String, spoken: String)? {
        guard seconds > 0, let meters = clean(meters) else { return nil }
        let long: DistanceUnit = unit == .lb ? .mi : .km
        switch ex.map(kind) ?? .other {
        case .bike:
            let speed = jsRound(meters / long.meters / (Double(seconds) / 3600) * 10) / 10
            guard speed >= 0.1, speed < 1000 else { return nil }
            return ("\(numText(speed)) \(unit == .lb ? "mph" : "km/h")", "\(numText(speed)) \(long.spoken) per hour")
        case .row, .ski:
            return per(Double(seconds) / meters * 500, "500 m", "500 meters")
        default:
            return per(Double(seconds) / meters * long.meters, long.rawValue, long == .mi ? "mile" : "kilometer")
        }
    }
    private static func per(_ seconds: Double, _ short: String, _ spoken: String) -> (text: String, spoken: String)? {
        guard seconds >= 1, seconds < 100 * 3600 else { return nil }
        return ("\(clockText(seconds)) /\(short)", "\(spokenTime(Int(seconds.rounded()))) per \(spoken)")
    }

    // MARK: Words

    /// "30:00, 3.1 mi". With `pace`, "30:00, 3.1 mi, 9:41 /mi". A set with only a distance leaves the time out.
    public static func setText(seconds: Int, meters: Double?, _ ex: Exercise?, _ unit: WeightUnit, pace: Bool = false) -> String {
        let distance = clean(meters)
        var out = seconds > 0 || distance == nil ? [clockText(Double(seconds))] : []
        if let distance { out.append(distanceText(distance, distanceUnit(ex, unit))) }
        if pace, let p = paceText(seconds: seconds, meters: meters, ex, unit) { out.append(p) }
        return out.joined(separator: ", ")
    }
    /// The same for VoiceOver and Siri: "30 minutes, 3.1 miles, 9 minutes 41 seconds per mile".
    public static func spoken(seconds: Int, meters: Double?, _ ex: Exercise?, _ unit: WeightUnit) -> String {
        let distance = clean(meters)
        var out = seconds > 0 || distance == nil ? [spokenTime(seconds)] : []
        if let distance {
            let u = distanceUnit(ex, unit)
            out.append("\(numText(fromMeters(distance, u))) \(u.spoken)")
        }
        if let p = pace(seconds, meters, ex, unit) { out.append(p.spoken) }
        return out.joined(separator: ", ")
    }
    /// A planned time: "20 min", "1 min 30 s", "20 to 30 min".
    public static func targetText(_ lo: Int, _ hi: Int) -> String {
        func one(_ s: Int) -> String {
            let m = s / 60, rest = s % 60
            return m == 0 ? "\(rest) s" : rest == 0 ? "\(m) min" : "\(m) min \(rest) s"
        }
        if lo == hi { return one(lo) }
        if lo % 60 == 0 && hi % 60 == 0 { return "\(lo / 60) to \(hi / 60) min" }
        return "\(one(lo)) to \(one(hi))"
    }

    // MARK: Typing and stepping

    /// Reads a typed time: "25" is 25 minutes, "25:30" and "25.30" (the number pad has no colon) are 25 minutes 30 seconds, "1:05:00" has hours.
    public static func seconds(typed: String) -> Int? {
        let parts = typed.trimmingCharacters(in: .whitespaces).split(omittingEmptySubsequences: false) { ":.,".contains($0) }.map(String.init)
        guard let first = parts.first, !first.isEmpty, parts.count <= 3 else { return nil }
        var values: [Int] = []
        for p in parts {
            if p.isEmpty { values.append(0); continue } // still typing
            guard p.count <= 4, p.allSatisfy({ $0.isASCII && $0.isNumber }), let v = Int(p) else { return nil }
            values.append(v)
        }
        if values.count == 1 { values.append(0) }
        guard values.dropFirst().allSatisfy({ $0 < 60 }) else { return nil }
        return values.reduce(0) { $0 * 60 + $1 }
    }
    /// One press of plus or minus: 15 seconds in short efforts, a minute after 3 minutes, 5 minutes after an hour.
    public static func nudge(_ seconds: Int, by presses: Int) -> Int {
        var s = max(0, seconds)
        for _ in 0..<min(500, abs(presses)) {
            // Going down from a boundary uses the smaller step below it.
            let at = presses > 0 ? s : s - 1
            let step = at < 180 ? 15 : at < 3600 ? 60 : 300
            s = presses > 0 ? (s / step + 1) * step : (max(0, s - 1) / step) * step
        }
        return min(maxSeconds, max(0, s))
    }

    // MARK: Totals

    /// Time and distance of the finished cardio sets in a workout. nil without any.
    public static func totals(_ s: Session, exercise: (String) -> Exercise?) -> (seconds: Int, meters: Double)? {
        var seconds = 0, meters = 0.0, any = false
        for e in s.exercises where exercise(e.exerciseId)?.isCardio == true {
            for x in e.sets where Coach.isHardSet(x) { any = true; seconds += max(0, x.reps); meters += clean(x.distanceM) ?? 0 }
        }
        return any ? (seconds, meters) : nil
    }
    /// "30:00, 3.1 mi"
    public static func totalsText(_ t: (seconds: Int, meters: Double), _ unit: WeightUnit) -> String { setText(seconds: t.seconds, meters: t.meters, nil, unit) }

    // MARK: Health

    /// Seconds a strength set takes with its rest, to weigh lifting against cardio.
    private static let strengthSet = 150
    /// The kind of cardio a workout mostly was, or nil for a strength workout. `planned` counts sets that are not done yet, for a workout that is starting.
    /// Different kinds together are `.other`.
    public static func mostly(_ s: Session, planned: Bool = false, exercise: (String) -> Exercise?) -> (kind: CardioKind, outdoor: Bool)? {
        var cardio = 0, strength = 0
        var kinds: [CardioKind] = [], outdoor: [Bool] = []
        for e in s.exercises {
            let sets = e.sets.filter { $0.type != .warmup && (planned || $0.done) }
            guard !sets.isEmpty else { continue }
            guard let ex = exercise(e.exerciseId), ex.isCardio else { strength += sets.count * strengthSet; continue }
            // A distance without a time is still cardio.
            cardio += sets.reduce(0) { $0 + max(strengthSet, $1.reps) }
            kinds.append(kind(ex)); outdoor.append(Coach.NameText(ex.name).has("outdoor"))
        }
        guard cardio > strength, let first = kinds.first else { return nil }
        return (kinds.allSatisfy { $0 == first } ? first : .other, outdoor.allSatisfy { $0 })
    }

    // MARK: Units in saved text

    /// Saved notes carry the distances of the day; this shows them in the unit chosen now.
    public static func inUnit(_ text: String, _ unit: WeightUnit) -> String {
        guard let pattern = try? NSRegularExpression(pattern: "(\\d+(?:\\.\\d+)?) (mi|km)\\b") else { return text }
        let want: DistanceUnit = unit == .lb ? .mi : .km
        var out = text
        // Last match first, so earlier positions stay valid.
        for m in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            guard let whole = Range(m.range, in: out), let number = Range(m.range(at: 1), in: text), let name = Range(m.range(at: 2), in: text),
                  let value = Double(text[number]), let from = DistanceUnit(rawValue: String(text[name])), from != want else { continue }
            out.replaceSubrange(whole, with: distanceText(value * from.meters, want))
        }
        return out
    }
}

// MARK: - What to do next time

extension Coach {
    /// A time to aim for, never a weight. Cardio follows the time in the routine; it does not climb by itself.
    static func prescribeCardio(_ re: RoutineExercise, exercise ex: Exercise, sessions: [Session], profile: Profile, now: Millis) -> Prescription {
        let n = max(1, re.sets), lo = max(1, re.repLo), hi = max(lo, re.repHi), name = lower(ex.name)
        func out(_ d: Decision, _ reps: [Int], _ reason: String) -> Prescription { Prescription(weightKg: 0, reps: reps, rir: re.rir, decision: d, reason: reason) }
        let all = exposures(sessions, ex.id)
        if all.first?.pain == true {
            let easy = min(lo, max(60, lo / 2))
            return out(.backOff, [easy], "You flagged pain on \(name) last time, so keep it short and easy, stop if it returns, and see a professional if it does.")
        }
        let last = performances(all).first
        if profile.suggestWeights == false, let sets = last?.sets, let end = sets.last {
            return out(.hold, (0..<n).map { $0 < sets.count ? sets[$0].reps : end.reps }, "Same as last time.")
        }
        if (profile.deloadUntil ?? 0) > now { return out(.deload, Array(repeating: lo, count: n), "This is a deload week, so go at an easy pace.") }
        guard let last, let newest = all.first else {
            // A run logged with a distance and no time has no time to repeat, but it was not the first.
            let byDistance = finished(sessions).contains { $0.exercises.contains { e in
                e.exerciseId == ex.id && e.sets.contains { $0.done && $0.reps <= 0 && ($0.distanceM ?? 0) > 0 }
            } }
            if byDistance {
                return out(.hold, Array(repeating: lo, count: n), "Last time you logged \(name) by distance with no time, so this is the time from your routine. Go at a pace you can keep up.")
            }
            return out(.start, Array(repeating: lo, count: n), "This is your first \(name) here, so pick a pace you can keep up the whole time.")
        }
        let gap = int(((now - newest.at) / dayMs).rounded(.down))
        if gap > K.layoffDays { return out(.hold, Array(repeating: lo, count: n), "It has been \(gap) days since your last \(name), so start at an easy pace.") }
        let times = last.sets.map(\.reps)
        let reps = (0..<n).map { min(hi, max(lo, $0 < times.count ? times[$0] : times[times.count - 1])) }
        return out(.hold, reps, "Last time you did \(list(times.map { clockText(Double($0)) })). Go at a pace you can keep up.")
    }

    /// Other cardio, the same kind first. `isUsable` has the last word on equipment and sore areas.
    static func cardioSubstitutes(for ex: Exercise, library: [Exercise], profile: Profile) -> [Substitute] {
        library.filter { $0.isCardio && $0.id != ex.id && isUsable($0, profile) }
            .map { o -> (sub: Substitute, score: Int) in
                let eased = ex.stresses.filter { !o.stresses.contains($0) }
                let gear = o.equipment.contains { $0 != .bodyweight } ? "uses a machine" : "needs no machine"
                let easier = eased.isEmpty ? "" : "is easier on the \(list(eased.map(words))) and "
                return (Substitute(exercise: o, why: "Also cardio. It \(easier)\(gear)."), (Cardio.kind(o) == Cardio.kind(ex) ? 4 : 0) + eased.count)
            }
            .stableSorted { $0.score != $1.score ? $0.score > $1.score : idLess($0.sub.exercise.id, $1.sub.exercise.id) }
            .prefix(8).map(\.sub)
    }
}

// MARK: - Stopwatch

/// A stopwatch for one cardio set. It remembers when it started, so locking the phone or closing the app does not stop it.
public struct CardioStopwatch: Codable, Hashable, Sendable {
    public var setId: String
    /// nil while paused.
    public var startedAt: Millis?
    /// Seconds counted before the latest start.
    public var banked: Double = 0
    public var isRunning: Bool { startedAt != nil }
    public func seconds(at now: Millis = nowMs()) -> Int {
        Int(min(Double(Cardio.maxSeconds), banked + (startedAt.map { max(0, now - $0) / 1000 } ?? 0)))
    }
}

public extension AppModel {
    /// The stopwatch of this set, running or paused. It lives on this device only; the other one gets the time once the set is logged.
    func stopwatch(for setId: String) -> CardioStopwatch? { stopwatch.flatMap { $0.setId == setId ? $0 : nil } }
    /// Starts it, or goes on after a pause. Starting it for another set drops the old one.
    func startStopwatch(_ setId: String, now: Millis = nowMs()) {
        var w = stopwatch(for: setId) ?? CardioStopwatch(setId: setId)
        guard !w.isRunning else { return }
        w.startedAt = now
        setStopwatch(w)
    }
    func pauseStopwatch(_ setId: String, now: Millis = nowMs()) {
        guard var w = stopwatch(for: setId), w.isRunning else { return }
        w.banked = Double(w.seconds(at: now)); w.startedAt = nil
        setStopwatch(w)
    }
    func clearStopwatch(_ setId: String) { if stopwatch(for: setId) != nil { setStopwatch(nil) } }

    /// "About 45 minutes" needs to know which exercises are cardio.
    func estimateMinutes(_ list: [RoutineExercise]) -> Int { Coach.estimateMinutes(list) { self.exercise($0) } }
    func cardioTotals(_ s: Session) -> (seconds: Int, meters: Double)? { Cardio.totals(s) { self.exercise($0) } }
    func mostlyCardio(_ s: Session, planned: Bool = false) -> (kind: CardioKind, outdoor: Bool)? { Cardio.mostly(s, planned: planned) { self.exercise($0) } }
}
