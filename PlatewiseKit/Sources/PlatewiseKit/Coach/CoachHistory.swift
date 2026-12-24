import Foundation

/// Turns raw sessions into "what happened last time" for one exercise.
extension Coach {
    struct Exposure {
        var at: Millis, sessionId: String, deload: Bool, pain: Bool
        var target: Target?
        /// Target RIR shown to the lifter that day.
        var rir: Int?
        /// Finished working sets (no warm-ups or drops).
        var sets: [SetLog]
        /// The weight that day was really about: the lower median, so a mid-session change does not decide.
        var weightKg: Double
        /// Sets at that weight, and sets at that weight or more.
        var atBase: [SetLog], atLeast: [SetLog]
        /// Working sets asked for that day; fewer than the routine's when the advice was to do fewer.
        var planned: Int
        /// First time out: the lifter guessed the weight.
        var guess: Bool
        /// Every prescribed rep was done at the prescribed weight.
        var met: Bool
        var changedWeight: Bool
        /// Prescription.heldBackKg, unless you lifted more than it suggested.
        var heldBack: Double?
    }
    static func isWork(_ s: SetLog) -> Bool { s.done && s.reps > 0 && (s.type == .working || s.type == .failure) }
    /// Newest first.
    static func finished(_ sessions: [Session]) -> [Session] {
        let done = sessions.filter { isSet($0.endedAt) }
        // Callers nearly always pass them in order already.
        if zip(done, done.dropFirst()).allSatisfy({ $0.startedAt >= $1.startedAt }) { return done }
        return done.stableSorted { $0.startedAt > $1.startedAt }
    }
    private static func same(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.05 }

    /// Newest first.
    static func exposures(_ sessions: [Session], _ exerciseId: String) -> [Exposure] { exposures(finished: finished(sessions), exerciseId) }
    static func exposures(finished: [Session], _ exerciseId: String) -> [Exposure] {
        var out: [Exposure] = []
        for s in finished {
            let ses = s.exercises.filter { $0.exerciseId == exerciseId }
            guard let first = ses.first else { continue }
            let all = ses.flatMap(\.sets), sets = all.filter(isWork), pain = all.contains { $0.pain == true }
            if sets.isEmpty && !pain { continue }
            let sorted = sets.map(\.weightKg).sorted()
            let kg = sorted.isEmpty ? 0 : sorted[(sorted.count - 1) / 2]
            let target = first.target, rx = first.prescription
            let asked = rx?.reps ?? []
            let inPlan = ses.reduce(0) { $0 + ($1.target?.sets ?? 0) }
            let met = !asked.isEmpty && sets.count >= asked.count && zip(asked, sets).allSatisfy { $1.reps >= $0 && $1.weightKg > (rx?.weightKg ?? 0) - 0.05 }
            out.append(Exposure(
                at: s.startedAt, sessionId: s.id, deload: s.isDeload == true, pain: pain, target: target, rir: rx?.rir ?? target?.rir, sets: sets, weightKg: kg,
                atBase: sets.filter { same($0.weightKg, kg) }, atLeast: sets.filter { $0.weightKg > kg - 0.05 },
                planned: target != nil ? (!asked.isEmpty && ses.count == 1 ? min(inPlan, asked.count) : inPlan) : all.filter { $0.type == .working || $0.type == .failure }.count,
                guess: rx?.decision == .start, met: met,
                changedWeight: !same(sorted.first ?? 0, sorted.last ?? 0),
                heldBack: kg <= (rx?.weightKg ?? 0) + 0.05 ? rx?.heldBackKg : nil))
        }
        return out
    }
    static func performances(_ e: [Exposure]) -> [Exposure] { e.filter { !$0.deload && !$0.sets.isEmpty } }

    /// First set harder than planned. If two or more later sets matched its reps, the reps win over the reported effort.
    private static func tooHard(_ e: Exposure, _ rir: Int) -> Bool {
        guard let first = e.atBase.first, let r = first.rir, r < rir - K.rirSlack else { return false }
        let rest = e.atBase.dropFirst()
        return !(rest.count >= 2 && rest.allSatisfy { $0.reps >= first.reps })
    }
    static func missed(_ e: Exposure, repLo: Int, rir: Int) -> Bool {
        let lo = e.target?.repLo ?? repLo
        return e.atBase.contains { $0.reps < lo } || tooHard(e, e.rir ?? rir)
    }
    /// Misses in a row, newest first. Guessed first weights and fully met prescriptions are not misses. A clear drop in weight starts the count again.
    static func missStreak(_ perf: [Exposure], repLo: Int, rir: Int) -> Int {
        var n = 0
        for (i, e) in perf.enumerated() {
            if e.guess || e.met || !missed(e, repLo: repLo, rir: rir) { break }
            if i > 0 && e.weightKg > perf[i - 1].weightKg * 1.03 + 0.01 { break }
            n += 1
        }
        return n
    }
}
