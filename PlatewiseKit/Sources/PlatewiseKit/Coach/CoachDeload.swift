import Foundation

extension Coach {
    /// Compound lifts missed twice running, last trained within a week of now.
    private static func stalledLifts(_ run: [Session], _ library: [Exercise], _ now: Millis) -> [Exercise] {
        let recent = Set(run.filter { now - $0.startedAt < 7 * dayMs }.flatMap { $0.exercises.map(\.exerciseId) })
        return library.filter { ex in
            guard ex.compound, recent.contains(ex.id) else { return false }
            // A miss streak is decided by the newest few workouts, so only those are read.
            let perf = performances(exposures(finished: newest(run, ex.id, K.stallMisses), ex.id))
            // Without a target there is no range to miss, so only reported effort can count.
            guard let first = perf.first else { return false }
            return now - first.at < 7 * dayMs && missStreak(perf, repLo: 0, rir: 2) >= K.stallMisses
        }
    }

    /// The newest `count` workouts with a working set of the exercise. `run` is newest first.
    private static func newest(_ run: [Session], _ id: String, _ count: Int) -> [Session] {
        var out: [Session] = []
        for s in run where s.exercises.contains(where: { $0.exerciseId == id && $0.sets.contains(where: isWork) }) {
            out.append(s)
            if out.count == count { break }
        }
        return out
    }

    public static func checkDeload(sessions: [Session], library: [Exercise], profile: Profile, now: Millis) -> DeloadAdvice {
        checkDeload(sessions: sessions, library: library, profile: profile, now: now, calendar: .current)
    }
    static func checkDeload(sessions: [Session], library: [Exercise], profile: Profile, now: Millis, calendar: Calendar) -> DeloadAdvice {
        func no(_ reason: String) -> DeloadAdvice { DeloadAdvice(due: false, reason: reason) }
        func due(_ trigger: String, _ reason: String) -> DeloadAdvice { DeloadAdvice(due: true, reason: reason, trigger: trigger) }
        // History comes in order, so most workouts fall in the same week as the one before. Asking the calendar is the slow part.
        var latest: Millis?
        func week(_ t: Millis) -> Millis {
            // Six days from a Monday is still that week, however the clocks changed in it.
            if let w = latest, t >= w, t < w + 6 * dayMs { return w }
            let w = weekStart(t, calendar: calendar)
            latest = w
            return w
        }
        if !profile.deloads { return no("Deload suggestions are turned off.") }
        if (profile.deloadUntil ?? 0) > now { return no("You are in a deload week now.") }
        if let snoozed = profile.deloadSnoozedAt, snoozed != 0, now - snoozed < K.Deload.snoozeDays * dayMs { return no("You postponed this. I will look again next week.") }
        // Only judge training since the last deload.
        let past = finished(sessions).filter { $0.startedAt <= now }
        let lastDeload = max(profile.lastDeloadAt ?? 0, profile.deloadUntil ?? 0, past.first { $0.isDeload == true }?.startedAt ?? 0)
        let run = past.filter { $0.startedAt > lastDeload && $0.isDeload != true }

        let tired = run.filter { now - $0.startedAt < 7 * dayMs && ($0.fatigue ?? 0) >= K.Deload.fatigue }.count
        if tired >= K.Deload.fatigueTimes { return due("fatigue", "You finished \(tired) workouts this week feeling very tired. An easier week would help you recover.") }

        // Two bad days early in a routine mean the weights are still being found, not that you are run down.
        let since = run.last { ($0.routineId ?? "") != "" && $0.routineId == profile.activeRoutineId }?.startedAt ?? 0
        let current = run.filter { $0.startedAt >= since }
        if Set(current.map { week($0.startedAt) }).count >= K.Deload.stallMinWeeks {
            let stalled = stalledLifts(current, library, now)
            if stalled.count >= K.Deload.stalledLifts {
                return due("stall", "\(list(stalled.prefix(3).enumerated().map { $0.offset > 0 ? lower($0.element.name) : $0.element.name })) have \(stalled.count > 2 ? "all" : "both") been stuck for two workouts. A lighter week often gets things moving.")
            }
        }

        let trained = Set(run.flatMap { $0.exercises.map(\.exerciseId) })
        // Effort drift compares a workout of the last week with one at most driftMaxDays before it.
        let window = run.filter { now - $0.startedAt <= (K.Deload.driftMaxDays + 7) * dayMs }
        for ex in library where ex.compound && ex.loading != .bodyweight && trained.contains(ex.id) {
            let perf = performances(exposures(finished: window, ex.id))
            guard let cur = perf.first, let a = cur.atBase.first, let left = a.rir, now - cur.at <= 7 * dayMs else { continue }
            func offIdeal(_ p: Exposure) -> Double { abs((cur.at - p.at) / dayMs - K.Deload.driftIdealDays) }
            let old = perf.filter { p in
                let d = (cur.at - p.at) / dayMs
                guard let b = p.atBase.first else { return false }
                return d >= K.Deload.driftMinDays && d <= K.Deload.driftMaxDays && abs(p.weightKg - cur.weightKg) < 0.05 && b.rir != nil && a.reps <= b.reps
            }.stableSorted { offIdeal($0) < offIdeal($1) }.first
            if let old, let was = old.atBase.first?.rir, was - left >= K.Deload.rirDrift {
                return due("effort-drift", "\(ex.name) at \(weightText(cur.weightKg, profile.unit)) left you \(was) reps in reserve \(roundInt((cur.at - old.at) / (7 * dayMs))) weeks ago and only \(left) now. That usually means you are tired, so take an easier week.")
            }
        }

        var perWeek: [Millis: Int] = [:]
        // A week of runs alone is not a week of lifting.
        let cardio = Set(library.filter(\.isCardio).map(\.id))
        for s in run where s.exercises.isEmpty || !s.exercises.allSatisfy({ cardio.contains($0.exerciseId) }) { perWeek[week(s.startedAt), default: 0] += 1 }
        let enough = max(1, (profile.daysPerWeek + 1) / 2)
        let stop = week(lastDeload)
        var weeks = 0, at = week(week(now) - dayMs)
        while at > stop, (perWeek[at] ?? 0) >= enough { weeks += 1; at = week(at - dayMs) }
        if weeks >= K.Deload.everyWeeks - 1 { return due("scheduled", "You have trained steadily for \(weeks) weeks. An easier week now lets the work sink in.") }
        return no(weeks > 0 ? "\(weeks) steady \(weeks == 1 ? "week" : "weeks") so far. No deload needed yet." : "No deload needed right now.")
    }
}
