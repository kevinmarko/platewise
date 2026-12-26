import Foundation

extension Coach {
    public static func isHardSet(_ s: SetLog) -> Bool { s.done && s.type != .warmup }
    /// Epley, reps capped at 12; nil when there is no load or no rep.
    public static func e1rm(weightKg: Double, reps: Int) -> Double? {
        guard weightKg > 0, reps >= 1 else { return nil }
        return reps < 2 ? weightKg : weightKg * (1 + Double(min(reps, K.e1rmMaxReps)) / 30)
    }

    public static func weeklyVolume(sessions: [Session], library: [Exercise], profile: Profile, weekStart: Millis) -> [MuscleVolume] {
        weeklyVolume(sessions: sessions, library: library, profile: profile, weekStart: weekStart, calendar: .current)
    }
    static func weeklyVolume(sessions: [Session], library: [Exercise], profile: Profile, weekStart: Millis, calendar: Calendar) -> [MuscleVolume] {
        // Calendar days, so clock changes do not matter.
        let end = calendar.date(byAdding: .day, value: 7, to: weekStart.date)?.ms ?? weekStart + 7 * dayMs
        let lib = byId(library)
        let week = sessions.filter { isSet($0.endedAt) && $0.startedAt >= weekStart && $0.startedAt < end }
        var sets = OrderedMap<Muscle, Double>()
        for m in K.majorMuscles { sets.set(m, 0) }
        for s in week { for se in s.exercises {
            let n = se.sets.filter(isHardSet).count
            if n > 0, let ex = lib[se.exerciseId] { for c in credit(ex) { sets.add(c.muscle, Double(n) * c.credit) } }
        } }
        let until = profile.deloadUntil ?? 0
        let deload = week.contains { $0.isDeload == true } || (until > weekStart + dayMs && until - 7 * dayMs < end - dayMs)
        let (lo, hi) = K.volumeTarget(profile.goal)
        let target = deload ? [jsRound(lo * K.Deload.sets), jsRound(hi * K.Deload.sets)] : [lo, hi]
        return sets.entries.map { MuscleVolume(muscle: $0.key, sets: $0.value, target: target) }
    }

    // MARK: Records
    private struct RecordKey: Hashable { var exerciseId: String; var kind: PersonalRecord.Kind }
    private static func walk(_ sessions: [Session], _ library: [Exercise]) -> (events: [PersonalRecord], best: [PersonalRecord]) {
        // Numbers on assisted machines and bands do not mean more work; timed and bodyweight sets have no one-rep max.
        let lib = byId(library).mapValues { ex -> (noLoad: Bool, noMax: Bool, cardio: Bool) in
            let noLoad = isAssisted(ex) || isBand(ex) || ex.isCardio
            return (noLoad, noLoad || ex.measure == .seconds || ex.loading == .bodyweight, ex.isCardio)
        }
        var best = OrderedMap<RecordKey, PersonalRecord>(), events: [PersonalRecord] = []
        for s in finished(sessions).reversed() {
            var day = OrderedMap<RecordKey, PersonalRecord>()
            for se in s.exercises {
                let info = lib[se.exerciseId] ?? (false, false, false)
                for x in se.sets where isHardSet(x) && (x.reps >= 1 || info.cardio) {
                    func offer(_ kind: PersonalRecord.Kind, _ value: Double?) {
                        guard let v = value, v != 0 else { return }
                        let key = RecordKey(exerciseId: se.exerciseId, kind: kind)
                        if let top = day[key], v <= top.value + 1e-6 { return }
                        day.set(key, PersonalRecord(exerciseId: se.exerciseId, kind: kind, value: v, weightKg: x.weightKg, reps: x.reps, at: s.startedAt, sessionId: s.id))
                    }
                    offer(.e1rm, info.noMax ? nil : e1rm(weightKg: x.weightKg, reps: x.reps))
                    offer(.weight, info.noLoad ? nil : x.weightKg)
                    offer(.reps, Double(x.reps))
                    // Longest and farthest. Which pace was better depends on the distance, so pace is not a record.
                    offer(.distance, info.cardio ? x.distanceM : nil)
                }
            }
            for (key, r) in day.entries {
                let old = best[key]
                if let old, r.value <= old.value + 1e-6 { continue }
                best.set(key, r)
                if old != nil { events.append(r) } // the first time sets a baseline; nothing was beaten yet
            }
        }
        return (events, best.entries.map(\.value))
    }
    /// One entry each time an earlier best was beaten (at most one per session, exercise and kind), oldest first.
    public static func personalRecords(_ sessions: [Session], library: [Exercise]) -> [PersonalRecord] { walk(sessions, library).events }
    /// Standing best per exercise and kind, first-ever results included.
    public static func currentBests(_ sessions: [Session], library: [Exercise]) -> [PersonalRecord] { walk(sessions, library).best }

    // MARK: Routines
    /// Rough minutes a workout takes: work, rest, changeovers and ramp-up for heavy lifts.
    public static func estimateMinutes(_ ex: [RoutineExercise], exercise: (String) -> Exercise? = { _ in nil }) -> Int {
        let cardio = Set(ex.map(\.exerciseId).filter { exercise($0)?.isCardio == true })
        func work(_ e: RoutineExercise) -> Double { cardio.contains(e.exerciseId) ? Double(e.repLo + e.repHi) / 2 : min(K.Time.maxSet, (Double(e.repLo + e.repHi) / 2) * K.Time.perRep) }
        var sec = 0.0, seen = Set<String>()
        for e in ex {
            sec += K.Time.changeover + (e.restSec >= K.heavyRest ? K.Time.heavyWarmup : 0)
            guard let group = e.supersetGroup, !group.isEmpty else { sec += Double(e.sets) * (work(e) + Double(e.restSec)); continue }
            guard seen.insert(group).inserted else { continue }
            let g = ex.filter { $0.supersetGroup == group }
            var round = 0
            while true {
                let now = g.filter { $0.sets > round }
                guard let rest = now.map(\.restSec).max() else { break }
                sec += now.reduce(0) { $0 + work($1) } + Double(now.count - 1) * K.Time.supersetSwitch + Double(rest)
                round += 1
            }
        }
        return roundInt(sec / 60)
    }

    public static func checkRoutine(_ r: Routine, library: [Exercise]) -> [RoutineHint] {
        let lib = byId(library)
        var sets = OrderedMap<Muscle, Double>(), direct: [Muscle: Double] = [:], days: [Muscle: Int] = [:], push = 0, pull = 0
        for d in r.days {
            var today = Set<Muscle>()
            for e in d.exercises {
                guard let ex = lib[e.exerciseId] else { continue }
                for c in credit(ex) {
                    sets.add(c.muscle, Double(e.sets) * c.credit)
                    if c.credit == 1 { direct[c.muscle, default: 0] += Double(e.sets) }
                    today.insert(c.muscle)
                }
                if isPush(ex) { push += e.sets }
                if isPull(ex) { pull += e.sets }
            }
            for m in today { days[m, default: 0] += 1 }
        }
        // The hints are about lifting. A day of cardio is neither missing exercises nor a day that trains a muscle.
        let filled = r.days.filter { d in d.exercises.contains { lib[$0.exerciseId]?.isCardio != true } }
        if filled.isEmpty && r.days.contains(where: { !$0.exercises.isEmpty }) { return [] }
        if filled.isEmpty { return [RoutineHint(level: .info, text: "Add a few exercises to get started.")] }
        var out: [RoutineHint] = []
        func say(_ level: RoutineHint.Level, _ text: String) { out.append(RoutineHint(level: level, text: capitalized(text))) }
        let empty = r.days.filter(\.exercises.isEmpty).map(\.name)
        if !empty.isEmpty { say(.info, "\(list(empty)) \(empty.count > 1 ? "have" : "has") no exercises yet.") }
        // Helper sets get some slack, the same as in generated routines.
        let over = sets.entries.filter { (direct[$0.key] ?? 0) > K.weeklySetCap || $0.value > K.weeklySetCap * K.totalCapFactor }.stableSorted { $0.value > $1.value }
        if !over.isEmpty { say(.warn, "\(list(over.map { "\(words($0.key)) (\(plain($0.value)))" })) \(over.count > 1 ? "get" : "gets") more than \(plain(K.weeklySetCap)) sets a week. Extra sets past that add little and cost recovery.") }
        if filled.count == 1 { say(.info, "With one day, do this workout twice a week so each muscle is trained twice.") } else {
            let none = K.majorMuscles.filter { days[$0] == nil }, once = K.majorMuscles.filter { days[$0] == 1 }
            if !none.isEmpty { say(.info, "Nothing here trains \(list(none.map(words))).") }
            if !once.isEmpty { say(.info, "Only one day trains \(list(once.map(words))). Twice a week works better for most people.") }
        }
        if Double(push) > Double(pull) * 1.5 + 2 { say(.info, "You have \(push) pushing sets and \(pull) pulling sets. A row or pulldown would even that out.") }
        return Array(out.prefix(4))
    }
    static func isPush(_ e: Exercise) -> Bool { e.pattern == .hPush || e.pattern == .vPush }
    static func isPull(_ e: Exercise) -> Bool { e.pattern == .hPull || e.pattern == .vPull }
}
