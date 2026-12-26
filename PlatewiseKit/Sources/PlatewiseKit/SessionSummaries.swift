import Foundation

// "Compared with last time" and the picture of a finished workout.
// Only done sets that are not warm-ups count, the same as `WorkoutLogic.totals`.

/// The working sets of one exercise in one workout, however many times it appears there.
public struct ExerciseNumbers: Hashable, Sendable {
    public var sets: Int
    /// All reps added up; seconds for timed exercises.
    public var reps: Int
    /// Most reps or longest hold in one set.
    public var longest: Int
    /// Heaviest weight; the least assistance on an assisted machine.
    public var weightKg: Double
    /// Weight times reps. Per-hand weights count twice; holds add no weight.
    public var volumeKg: Double
    /// Cardio: metres, and the seconds of the sets that have a distance.
    public var meters: Double = 0
    public var secondsWithDistance: Int = 0
    /// The metres of the sets that also have a time, so pace is not flattered by distance alone.
    public var pacedMeters: Double = 0
}

/// One exercise of a workout next to the previous time it was done.
public struct ExerciseComparison: Identifiable, Hashable, Sendable {
    public struct Row: Identifiable, Hashable, Sendable {
        public var label: String
        public var value: String
        /// "up 5 lb", "down 2" or "same"; nil the first time.
        public var change: String?
        public var id: String { label }
        public var text: String { change.map { "\(value), \($0)" } ?? value }
    }
    /// The exercise id.
    public var id: String
    public var name: String
    public var loading: Loading?
    public var measure: Measure
    public var assisted: Bool
    public var band: Bool
    public var now: ExerciseNumbers
    /// nil = the first time.
    public var before: ExerciseNumbers?
    /// When that earlier workout started.
    public var beforeDate: Millis?
    /// The exercise itself when it is cardio. Its rows are time, distance and pace.
    var cardio: Exercise?

    public func rows(_ unit: WeightUnit) -> [Row] {
        if let cardio { return cardioRows(cardio, unit) }
        let timed = measure == .seconds
        func count(_ label: String, _ path: KeyPath<ExerciseNumbers, Int>, _ noun: String?) -> Row {
            func say(_ n: Int) -> String { noun.map { plural(n, $0) } ?? "\(n)" }
            let value = now[keyPath: path]
            let change = before.map { b -> String in
                let d = value - b[keyPath: path]
                return d == 0 ? "same" : "\(d > 0 ? "up" : "down") \(say(abs(d)))"
            }
            return Row(label: label, value: say(value), change: change)
        }
        var out = [count("Sets", \.sets, nil), count(timed ? "Total time" : "Total reps", \.reps, timed ? "second" : nil)]
        if timed { out.append(count("Longest set", \.longest, "second")) }

        if now.weightKg > 0 || (before?.weightKg ?? 0) > 0 {
            let value = fromKg(now.weightKg, unit)
            let change = before.map { b -> String in
                let d = value - fromKg(b.weightKg, unit)
                return abs(d) < 0.01 ? "same" : "\(d > 0 ? "up" : "down") \(numText(abs(d))) \(unit.rawValue)"
            }
            let label = assisted ? "Least assistance" : loading == .bodyweight && !band ? "Top added weight" : "Top weight"
            out.append(Row(label: label, value: weightText(now.weightKg, unit) + (loading == .perHand ? " in each hand" : ""), change: change))
        }
        // A number on an assisted machine or a band is not weight moved.
        if !timed && !assisted && !band && (now.volumeKg > 0 || (before?.volumeKg ?? 0) > 0) {
            func whole(_ kg: Double) -> Int { Int(fromKg(kg, unit).rounded()) }
            let value = whole(now.volumeKg)
            let change = before.map { b -> String in
                let d = value - whole(b.volumeKg)
                return d == 0 ? "same" : "\(d > 0 ? "up" : "down") \(abs(d).formatted()) \(unit.rawValue)"
            }
            out.append(Row(label: loading == .bodyweight ? "Total added weight" : "Total weight", value: "\(value.formatted()) \(unit.rawValue)", change: change))
        }
        return out
    }
    private func cardioRows(_ ex: Exercise, _ unit: WeightUnit) -> [Row] {
        func change(_ d: Double, _ say: (Double) -> String) -> String { abs(d) < 0.001 ? "same" : "\(d > 0 ? "up" : "down") \(say(abs(d)))" }
        var out: [Row] = []
        if now.sets > 1 || (before?.sets ?? 1) > 1 {
            out.append(Row(label: "Sets", value: "\(now.sets)", change: before.map { change(Double(now.sets - $0.sets)) { numText($0) } }))
        }
        if now.reps > 0 { out.append(Row(label: "Time", value: clockText(Double(now.reps)), change: before.map { change(Double(now.reps - $0.reps)) { clockText($0) } })) }
        if now.meters > 0 {
            let u = Cardio.distanceUnit(ex, unit), value = Cardio.fromMeters(now.meters, u)
            // Against a time with no distance there is nothing to compare.
            let old = before.flatMap { $0.meters > 0 ? Cardio.fromMeters($0.meters, u) : nil }
            out.append(Row(label: "Distance", value: "\(numText(value)) \(u.rawValue)", change: old.map { change(value - $0) { "\(numText($0)) \(u.rawValue)" } }))
        }
        if let pace = Cardio.paceText(seconds: now.secondsWithDistance, meters: now.pacedMeters, ex, unit) {
            var change: String?
            if let before, let old = Cardio.paceText(seconds: before.secondsWithDistance, meters: before.pacedMeters, ex, unit) {
                let faster = now.pacedMeters / Double(now.secondsWithDistance) > before.pacedMeters / Double(before.secondsWithDistance)
                change = old == pace ? "same" : faster ? "faster" : "slower"
            }
            out.append(Row(label: [.bike].contains(Cardio.kind(ex)) ? "Average speed" : "Average pace", value: pace, change: change))
        }
        return out
    }
}

public enum SessionComparison {
    /// The done working sets per exercise, in the order the exercises were first done.
    static func working(_ s: Session) -> [(exerciseId: String, sets: [SetLog])] {
        var order: [String] = [], sets: [String: [SetLog]] = [:]
        for e in s.exercises {
            let done = e.sets.filter { $0.done && $0.type != .warmup }
            guard !done.isEmpty else { continue }
            if sets[e.exerciseId] == nil { order.append(e.exerciseId) }
            sets[e.exerciseId, default: []] += done
        }
        return order.map { ($0, sets[$0] ?? []) }
    }
    static func numbers(_ sets: [SetLog], _ ex: Exercise?) -> ExerciseNumbers {
        let weights = sets.map(\.weightKg)
        let assisted = ex.map(Coach.isAssisted) ?? false
        let volume = ex?.measure == .seconds ? 0 : sets.reduce(0) { $0 + $1.weightKg * Double($1.reps) } * (ex?.loading == .perHand ? 2 : 1)
        let far = sets.filter { ($0.distanceM ?? 0) > 0 }
        return ExerciseNumbers(sets: sets.count, reps: sets.reduce(0) { $0 + $1.reps }, longest: sets.map(\.reps).max() ?? 0,
                               weightKg: (assisted ? weights.min() : weights.max()) ?? 0, volumeKg: volume,
                               meters: far.reduce(0) { $0 + ($1.distanceM ?? 0) }, secondsWithDistance: far.reduce(0) { $0 + ($1.reps) },
                               pacedMeters: far.filter { $0.reps > 0 }.reduce(0) { $0 + ($1.distanceM ?? 0) })
    }

    /// Each exercise of `session` against the latest finished workout that started before it and has working sets of that exercise.
    public static func compare(_ session: Session, sessions: [Session], exercise: (String) -> Exercise?) -> [ExerciseComparison] {
        let earlier = sessions.filter { $0.id != session.id && $0.endedAt != nil && $0.startedAt < session.startedAt }
            .sorted { $0.startedAt > $1.startedAt }
        return working(session).map { entry in
            let ex = exercise(entry.exerciseId)
            var out = ExerciseComparison(id: entry.exerciseId, name: ex?.name ?? "Removed exercise", loading: ex?.loading,
                                         measure: ex?.measure ?? .reps, assisted: ex.map(Coach.isAssisted) ?? false,
                                         band: ex.map(Coach.isBand) ?? false, now: numbers(entry.sets, ex),
                                         cardio: ex?.isCardio == true ? ex : nil)
            for old in earlier {
                guard let sets = working(old).first(where: { $0.exerciseId == entry.exerciseId })?.sets else { continue }
                out.before = numbers(sets, ex)
                out.beforeDate = old.startedAt
                break
            }
            return out
        }
    }
}

/// What goes on the picture of a finished workout. It holds only what happened in the workout:
/// no bodyweight, notes, effort ratings or health data.
public struct WorkoutShareCard: Hashable, Sendable {
    public static let exerciseLimit = 8
    public static let recordLimit = 4

    public struct TopSet: Hashable, Sendable {
        public var name: String
        public var text: String
    }
    public var name: String
    public var startedAt: Millis
    public var duration: String
    public var sets: Int
    /// nil when no weight was moved.
    public var totalWeight: String?
    /// "30:00, 3.1 mi"; nil without cardio.
    public var cardio: String?
    public var recordCount: Int
    public var records: [String]
    public var moreRecords: Int
    public var exercises: [TopSet]
    public var moreExercises: Int

    public init(session: Session, sessions: [Session], library: [Exercise], unit: WeightUnit) {
        let byId = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let totals = WorkoutLogic.totals(session) { byId[$0] }
        name = session.name
        startedAt = session.startedAt
        let minutes = max(0, Int((((session.endedAt ?? session.startedAt) - session.startedAt) / 60_000).rounded()))
        duration = minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
        sets = totals.sets
        let volume = Int(fromKg(totals.volumeKg, unit).rounded())
        totalWeight = volume > 0 ? "\(volume.formatted()) \(unit.rawValue)" : nil
        cardio = Cardio.totals(session) { byId[$0] }.map { Cardio.totalsText($0, unit) }

        // Only history up to this workout can decide what was a record on the day.
        let history = sessions.filter { $0.id != session.id && $0.startedAt < session.startedAt } + [session]
        let events = Coach.personalRecords(history.sorted { $0.startedAt > $1.startedAt }, library: library).filter { $0.sessionId == session.id }
        recordCount = events.count
        records = events.prefix(Self.recordLimit).map { r in
            let ex = byId[r.exerciseId]
            let what: String
            switch r.kind {
            case .e1rm: what = "estimated 1-rep max \(weightText(r.value, unit))"
            case .weight: what = "heaviest set, \(Self.setText(r.weightKg, r.reps, ex, unit))"
            case .reps where ex?.isCardio == true: what = "longest, \(clockText(r.value))"
            case .distance: what = "farthest, \(Cardio.distanceText(r.value, Cardio.distanceUnit(ex, unit)))"
            case .reps: what = "\(ex?.measure == .seconds ? "longest set" : "most reps"), \(Self.setText(r.weightKg, r.reps, ex, unit))"
            }
            return "\(ex?.name ?? "Removed exercise"): \(what)"
        }
        moreRecords = max(0, events.count - Self.recordLimit)

        let done = SessionComparison.working(session)
        exercises = done.prefix(Self.exerciseLimit).map { entry in
            let ex = byId[entry.exerciseId]
            if let ex, ex.isCardio {
                let top = entry.sets.max { ($0.distanceM ?? 0, $0.reps) < ($1.distanceM ?? 0, $1.reps) }
                return TopSet(name: ex.name, text: top.map { Cardio.setText(seconds: $0.reps, meters: $0.distanceM, ex, unit, pace: true) } ?? "")
            }
            // Heaviest, then most reps. On an assisted machine less help is the harder set.
            let sign: Double = ex.map(Coach.isAssisted) == true ? -1 : 1
            let top = entry.sets.max { ($0.weightKg * sign, $0.reps) < ($1.weightKg * sign, $1.reps) }
            return TopSet(name: ex?.name ?? "Removed exercise", text: top.map { Self.setText($0.weightKg, $0.reps, ex, unit) } ?? "")
        }
        moreExercises = max(0, done.count - Self.exerciseLimit)
    }

    static func setText(_ kg: Double, _ reps: Int, _ ex: Exercise?, _ unit: WeightUnit) -> String {
        let amount = plural(reps, ex?.measure == .seconds ? "second" : "rep")
        let load: String
        if ex.map(Coach.isAssisted) == true { load = "\(weightText(kg, unit)) assistance" }
        else if ex?.loading == .bodyweight { load = kg > 0 ? "\(weightText(kg, unit)) added" : "Bodyweight" }
        else { load = weightText(kg, unit) + (ex?.loading == .perHand ? " in each hand" : "") }
        return "\(load), \(amount)"
    }

    /// The whole card read out, for VoiceOver. `day` is the date as shown.
    public func spoken(day: String) -> String {
        var parts = [name, day, duration, plural(sets, "set")]
        if let totalWeight { parts.append("total weight \(totalWeight)") }
        if let cardio { parts.append("cardio \(cardio)") }
        if recordCount > 0 {
            parts.append("\(plural(recordCount, "record")) set")
            parts += records
            if moreRecords > 0 { parts.append("and \(moreRecords) more") }
        }
        parts += exercises.map { "\($0.name): \($0.text)" }
        if moreExercises > 0 { parts.append("and \(moreExercises) more") }
        return parts.joined(separator: ". ")
    }
}

public extension AppModel {
    func comparison(_ s: Session) -> [ExerciseComparison] {
        SessionComparison.compare(s, sessions: sessions) { self.exercise($0) }
    }
    func shareCard(_ s: Session) -> WorkoutShareCard {
        WorkoutShareCard(session: s, sessions: sessions, library: library, unit: unit)
    }
}
