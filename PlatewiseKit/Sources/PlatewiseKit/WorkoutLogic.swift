import Foundation

/// Pure helpers. The current set always comes from the data, so jumping around cannot confuse it.
public enum WorkoutLogic {
    public static let warmupRest = 60, defaultRest = 90

    /// First unlogged set after the last logged one, else the first unlogged.
    public static func currentSet(_ ex: SessionExercise) -> SetLog? {
        let last = ex.sets.lastIndex { $0.done } ?? -1
        return ex.sets.enumerated().first { $0.offset > last && !$0.element.done }?.element ?? ex.sets.first { !$0.done }
    }
    static func open(_ ex: SessionExercise) -> Bool { ex.sets.contains { !$0.done } }
    static func hard(_ ex: SessionExercise) -> Int { ex.sets.filter { $0.done && $0.type != .warmup }.count }

    /// The exercise to do now; nil when everything is logged.
    public static func nextUp(_ s: Session) -> SessionExercise? {
        let list = s.exercises
        // An exercise swapped away keeps its pain flag, and that flagged set is not waiting to be done.
        let left = Set(list.compactMap(\.substitutedFrom))
        func open(_ e: SessionExercise) -> Bool { e.sets.contains { !$0.done && ($0.pain != true || !left.contains(e.exerciseId)) } }
        var at = -1, time: Millis = 0, warm = false
        for (i, e) in list.enumerated() { for x in e.sets where x.done && (x.completedAt ?? 0) >= time { time = x.completedAt ?? 0; at = i; warm = x.type == .warmup } }
        guard at >= 0 else { return list.first(where: open) }
        let cur = list[at], after = Array(list[(at + 1)...]) + Array(list[..<at])
        if warm && open(cur) { return cur }
        if let g = cur.target?.supersetGroup, let partner = after.first(where: { $0.target?.supersetGroup == g && open($0) }) { return partner }
        return open(cur) ? cur : after.first(where: open)
    }
    /// Seconds to rest after `set`; 0 between superset partners or when nothing is left.
    public static func restAfter(_ s: Session, _ ex: SessionExercise, _ set: SetLog) -> Int {
        guard let next = nextUp(s) else { return 0 }
        if set.type == .warmup { return warmupRest }
        if let g = ex.target?.supersetGroup, next.id != ex.id, next.target?.supersetGroup == g, hard(next) < hard(ex) { return 0 }
        return ex.target?.restSec ?? defaultRest
    }
    /// "Set 2 of 3" or "Warm-up 1 of 2".
    public static func position(_ ex: SessionExercise, _ set: SetLog) -> String {
        let warm = set.type == .warmup
        let same = ex.sets.filter { ($0.type == .warmup) == warm }
        return "\(warm ? "Warm-up" : "Set") \((same.firstIndex { $0.id == set.id } ?? 0) + 1) of \(same.count)"
    }
    /// The matching set (same kind and position) from the last time this exercise was logged.
    public static func previousSet(_ sessions: [Session], _ ex: SessionExercise, _ set: SetLog) -> SetLog? {
        let warm = set.type == .warmup
        guard let n = ex.sets.filter({ ($0.type == .warmup) == warm }).firstIndex(where: { $0.id == set.id }) else { return nil }
        for s in sessions {
            let done = s.exercises.filter { $0.exerciseId == ex.exerciseId }.flatMap(\.sets).filter(\.done)
            guard !done.isEmpty else { continue }
            let same = done.filter { ($0.type == .warmup) == warm }
            return n < same.count ? same[n] : nil
        }
        return nil
    }
    /// Sets logged and total weight moved. Per-hand weights count twice; holds and cardio add no weight.
    public static func totals(_ s: Session, exercise: (String) -> Exercise?) -> (sets: Int, volumeKg: Double) {
        var sets = 0, kg = 0.0
        for e in s.exercises {
            let info = exercise(e.exerciseId)
            // A number on an assisted machine or a band is not weight moved.
            let lifted = info.map { $0.measure != .seconds && !Coach.isAssisted($0) && !Coach.isBand($0) } ?? true
            for x in e.sets where x.done && x.type != .warmup {
                sets += 1
                if lifted { kg += x.weightKg * Double(x.reps) * (info?.loading == .perHand ? 2 : 1) }
            }
        }
        return (sets, kg)
    }
    static func set(_ type: SetType, _ kg: Double, _ reps: Int) -> SetLog { SetLog(type: type, weightKg: kg, reps: reps) }

    public static func defaultTarget(_ ex: Exercise?, _ p: Profile) -> Target {
        if ex?.isCardio == true { return Target(sets: 1, repLo: Cardio.defaultSeconds, repHi: Cardio.defaultSeconds, rir: 3, restSec: Cardio.defaultRest) }
        let r = ex?.measure == .seconds ? (20, 45) : p.goal == .strength ? (3, 6) : p.goal == .muscle ? (8, 12) : (6, 12)
        return Target(sets: 3, repLo: r.0, repHi: r.1, rir: 2, restSec: ex?.compound == true ? 150 : 75)
    }
    /// Turns a planned exercise into sets with suggested weights and warm-ups filled in.
    public static func build(_ re: RoutineExercise, exercise ex: Exercise?, sessions: [Session], profile: Profile, now: Millis, warmups: Bool = true, count: Int? = nil) -> SessionExercise {
        let refer = Coach.assessScreening(profile.screening).status == .refer
        let rx = ex.flatMap { refer ? nil : Coach.prescribe(re, exercise: $0, sessions: sessions, profile: profile, now: now) }
        var out = SessionExercise(exerciseId: re.exerciseId, target: Target(sets: re.sets, repLo: re.repLo, repHi: re.repHi, rir: re.rir, restSec: re.restSec, supersetGroup: re.supersetGroup), prescription: rx, note: re.note)
        // With no suggestions at all (the health answers), a typed weight is still what you asked for.
        let asked = rx == nil ? re.weightKg : rx?.weightKg
        let kg = asked ?? ex.map { Coach.barFor($0, profile) } ?? 0
        if warmups, let ex, Coach.getsWarmup(restSec: re.restSec, exercise: ex), let w = rx?.weightKg, w > 0 {
            out.sets = Coach.warmupSets(workingKg: kg, exercise: ex, profile: profile).map { set(.warmup, $0.weightKg, $0.reps) }
        }
        let reps = rx.map(\.reps).flatMap { $0.isEmpty ? nil : $0 } ?? Array(repeating: re.repLo, count: max(1, re.sets))
        for i in 0..<max(0, count ?? reps.count) { out.sets.append(set(.working, kg, i < reps.count ? reps[i] : reps[reps.count - 1])) }
        return out
    }
}

/// Routine editing helpers.
public enum RoutineLogic {
    /// A superset is a run of neighbours in one group. Drops lone members and splits broken runs.
    public static func tidySupersets(_ list: inout [RoutineExercise]) {
        var used = Set<String>(), i = 0
        while i < list.count {
            let g = list[i].supersetGroup
            var end = i + 1
            if let g { while end < list.count && list[end].supersetGroup == g { end += 1 } }
            if let g {
                let next: String? = end - i < 2 ? nil : used.contains(g) ? uid() : g
                for k in i..<end { list[k].supersetGroup = next }
                used.insert(g)
            }
            i = end
        }
    }
    public static func linkedToNext(_ list: [RoutineExercise], _ i: Int) -> Bool { i + 1 < list.count && list[i].supersetGroup != nil && list[i].supersetGroup == list[i + 1].supersetGroup }
    public static func setLink(_ list: inout [RoutineExercise], _ i: Int, on: Bool) {
        guard i >= 0, i + 1 < list.count else { return }
        if on {
            let g = list[i].supersetGroup ?? list[i + 1].supersetGroup ?? uid(), other = list[i + 1].supersetGroup
            for k in list.indices where k == i || k == i + 1 || (other != nil && list[k].supersetGroup == other) { list[k].supersetGroup = g }
        } else if let g = list[i].supersetGroup {
            let tail = uid(); var k = i + 1
            while k < list.count && list[k].supersetGroup == g { list[k].supersetGroup = tail; k += 1 }
        }
        tidySupersets(&list)
    }
    /// Keeps the fewest reps at or under the most. The end typed last wins.
    public static func orderReps(_ e: inout RoutineExercise, keepingFewest: Bool) {
        guard e.repLo > e.repHi else { return }
        if keepingFewest { e.repHi = e.repLo } else { e.repLo = e.repHi }
    }
    /// Sets, reps and rest a newly added exercise starts with.
    public static func newExercise(_ ex: Exercise) -> RoutineExercise {
        if ex.isCardio { return RoutineExercise(exerciseId: ex.id, sets: 1, repLo: Cardio.defaultSeconds, repHi: Cardio.defaultSeconds, rir: 3, restSec: Cardio.defaultRest) }
        let (lo, hi, rest) = ex.measure == .seconds ? (30, 45, 60) : !ex.compound ? (10, 15, 60) : ex.loading == .barbell ? (5, 8, 150) : (8, 12, 90)
        return RoutineExercise(exerciseId: ex.id, sets: 3, repLo: lo, repHi: hi, rir: 2, restSec: rest)
    }
    public static func copyDay(_ d: RoutineDay, name: String? = nil) -> RoutineDay {
        var groups: [String: String] = [:]
        return RoutineDay(name: name ?? d.name, exercises: d.exercises.map { x in
            var y = x; y.id = uid()
            if let g = x.supersetGroup { let n = groups[g] ?? uid(); groups[g] = n; y.supersetGroup = n }
            return y
        })
    }
    /// The workout after the last one finished from this routine, else the first.
    public static func nextDay(_ r: Routine, sessions: [Session]) -> RoutineDay? {
        guard !r.days.isEmpty else { return nil }
        let last = sessions.first { $0.routineId == r.id && $0.dayId != nil && $0.endedAt != nil }
        let i = last.flatMap { s in r.days.firstIndex { $0.id == s.dayId } } ?? -1
        return r.days[(i + 1) % r.days.count]
    }
    /// Sets for one pass through every workout: main muscles count 1, helpers 0.5.
    public static func plannedSets(_ r: Routine, exercise: (String) -> Exercise?) -> [Muscle: Double] {
        var out: [Muscle: Double] = [:]
        for x in r.days.flatMap(\.exercises) { if let e = exercise(x.exerciseId), !e.isCardio { for m in e.primary { out[m, default: 0] += Double(x.sets) }; for m in e.secondary { out[m, default: 0] += Double(x.sets) * 0.5 } } }
        return out
    }
}

public enum ExerciseSearch {
    static func fold(_ s: String) -> String { s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US")).replacingOccurrences(of: "-", with: " ") }
    /// The lifts most people look for, shown first when nothing is typed.
    static let common: [String: Int] = {
        let ids = "barbell-back-squat barbell-bench-press barbell-deadlift barbell-overhead-press barbell-row pull-up lat-pulldown dumbbell-bench-press dumbbell-incline-press seated-cable-row dumbbell-row barbell-rdl dumbbell-rdl leg-press leg-extension lying-leg-curl goblet-squat bulgarian-split-squat walking-lunge barbell-hip-thrust dumbbell-shoulder-press dumbbell-lateral-raise face-pull cable-fly push-up dumbbell-curl hammer-curl triceps-pushdown barbell-skull-crusher standing-calf-raise machine-calf-raise plank hanging-knee-raise cable-crunch treadmill-run stationary-bike rowing-machine outdoor-run treadmill-walk elliptical".split(separator: " ")
        return Dictionary(uniqueKeysWithValues: ids.enumerated().map { (String($0.element), $0.offset) })
    }()
    /// One typo allowed in words of four letters or more.
    static func close(_ a: Substring, _ b: Substring) -> Bool {
        if b.hasPrefix(a) { return true }
        guard a.count >= 4 else { return false }
        let x = Array(a), y = Array(b.prefix(a.count + 1))
        var row = Array(0...y.count)
        for i in 1...x.count { var prev = row[0]; row[0] = i; for j in stride(from: 1, through: y.count, by: 1) { let t = row[j]; row[j] = min(row[j] + 1, row[j - 1] + 1, prev + (x[i - 1] == y[j - 1] ? 0 : 1)); prev = t } }
        return (row.min() ?? 9) <= 1
    }
    /// With a muscle, cardio is left out: someone looking for quads wants to lift. "cardio" finds all of it.
    public static func find(_ query: String, in library: [Exercise], muscle: Muscle? = nil, owned: [Equipment]? = nil, cardioOnly: Bool = false) -> [Exercise] {
        let words = fold(query).split(separator: " "), allCardio = words == ["cardio"]
        func rank(_ e: Exercise) -> Int { common[e.id] ?? 999 }
        var scored: [(Int, Int, Exercise)] = []
        for e in library {
            if e.isCardio ? muscle != nil : cardioOnly { continue }
            if let muscle, !e.primary.contains(muscle), !e.secondary.contains(muscle) { continue }
            if let owned, !e.equipment.allSatisfy({ $0 == .bodyweight || owned.contains($0) }) { continue }
            var score = muscle.map { e.primary.contains($0) ? 0 : 1 } ?? 0
            if !words.isEmpty && !(allCardio && e.isCardio) {
                let names = ([e.name] + (e.aliases ?? [])).map(fold)
                guard let best = names.compactMap({ n -> Int? in
                    let q = words.joined(separator: " ")
                    if n == q { return 0 }; if n.hasPrefix(q) { return 1 }; if n.contains(q) { return 2 }
                    let parts = n.split(separator: " ")
                    if words.allSatisfy({ w in parts.contains { $0.hasPrefix(w) } }) { return 3 }
                    return words.allSatisfy({ w in parts.contains { close(w, $0) } }) ? 4 : nil
                }).min() else { continue }
                score += best * 2
            }
            scored.append((score, rank(e), e))
        }
        return scored.sorted { ($0.0, $0.1, $0.2.name) < ($1.0, $1.1, $1.2.name) }.map(\.2)
    }
}
