import Foundation

extension Coach {
    private static let maxNotes = 5

    public static func reviewSession(_ s: Session, previous: [Session], library: [Exercise], profile: Profile, now: Millis) -> [ReviewNote] {
        let lib = byId(library), unit = profile.unit
        var cur = s
        cur.endedAt = s.endedAt ?? now
        let before = previous.filter { isSet($0.endedAt) && $0.id != s.id }
        let all = finished([cur] + before), isDeload = cur.isDeload == true
        let sets = cur.exercises.flatMap(\.sets).filter(isHardSet).count
        let ids = cur.exercises.map(\.exerciseId).uniqued()
        var refer: [ReviewNote] = [], wins: [ReviewNote] = [], watch: [ReviewNote] = []
        var next: [(note: ReviewNote, order: Int)] = []

        var hurt = Set<String>()
        for id in ids {
            let ups = exposures(finished: all, id)
            guard let first = ups.first, first.sessionId == cur.id, first.pain else { continue }
            hurt.insert(id)
            let n = ups.filter { $0.pain && cur.startedAt - $0.at <= K.painWindow }.count, name = lower(lib[id]?.name ?? "this exercise")
            refer.append(n >= K.painSessions
                ? ReviewNote(kind: .refer, text: "You have flagged pain on \(name) in \(n) recent workouts. Swap it for another exercise and see a doctor or physio before you go back to it.", exerciseId: id)
                : ReviewNote(kind: .watch, text: "You flagged pain on \(name). Next time starts \(lib[id]?.isCardio == true ? "shorter" : "lighter"). If it comes back or does not settle, see a doctor or physio.", exerciseId: id))
        }
        if sets == 0 { return refer.isEmpty ? [ReviewNote(kind: .next, text: "No sets were ticked off, so your next weights stay as they were.")] : Array(refer.prefix(maxNotes)) }

        // Records only count against an earlier workout with the same exercise.
        if !isDeload {
            // Records are kept per exercise, so the rest of the history can be left out.
            let wanted = Set(ids)
            let related = before.compactMap { s -> Session? in
                var s = s; s.exercises.removeAll { !wanted.contains($0.exerciseId) }
                return s.exercises.isEmpty ? nil : s
            }
            let old = currentBests(related, library: library), mine = currentBests([cur], library: library)
            for id in ids where !hurt.contains(id) {
                guard let ex = lib[id] else { continue }
                func pair(_ kind: PersonalRecord.Kind) -> (a: PersonalRecord, b: PersonalRecord)? {
                    guard let a = mine.first(where: { $0.exerciseId == id && $0.kind == kind }), let b = old.first(where: { $0.exerciseId == id && $0.kind == kind }), a.value > b.value + 0.05 else { return nil }
                    return (a, b)
                }
                func win(_ text: String) { wins.append(ReviewNote(kind: .win, text: text, exerciseId: id)) }
                let timed = ex.measure == .seconds
                if ex.isCardio {
                    if let r = pair(.reps) { win("Longest \(lower(ex.name)) yet: \(clockText(r.a.value)), up from \(clockText(r.b.value)).") }
                    else if let d = pair(.distance) {
                        let u = Cardio.distanceUnit(ex, unit), new = Cardio.distanceText(d.a.value, u), old = Cardio.distanceText(d.b.value, u)
                        if new != old { win("Farthest \(lower(ex.name)) yet: \(new), up from \(old).") }
                    }
                    continue
                }
                if let w = pair(.weight) { win("Heaviest \(lower(ex.name)) yet: \(setsText([w.a.reps], w.a.weightKg, ex, unit)), up from \(loadText(w.b.weightKg, ex, unit)).") }
                else if let e = pair(.e1rm) { win("Best \(lower(ex.name)) set yet: \(setsText([e.a.reps], e.a.weightKg, ex, unit)). Your estimated one-rep max is now about \(roundInt(fromKg(e.a.value, unit))) \(unit.rawValue).") } // an estimate, so no decimals
                else if ex.loading == .bodyweight || timed, let r = pair(.reps) { win("Most \(timed ? "seconds" : "reps") yet on \(lower(ex.name)): \(plain(r.a.value)), up from \(plain(r.b.value)).") }
            }
        }
        if before.isEmpty { wins.append(ReviewNote(kind: .win, text: "First workout logged, with \(plural(sets, "set")). Next time I have real numbers to work from.")) }
        else if wins.isEmpty {
            let planned = isDeload ? 0 : cur.exercises.reduce(0) { $0 + ($1.target?.sets ?? 0) }
            let whole = planned > 0 && cur.exercises.allSatisfy { e in e.target.map { e.sets.filter(isHardSet).count >= $0.sets } ?? true }
            wins.append(ReviewNote(kind: .win, text: isDeload ? "Easy workout done, \(plural(sets, "set")). That is what a deload is for." : whole ? "You finished every planned set, \(sets) in all." : "\(plural(sets, "set")) done and logged."))
        }

        if !isDeload && assessScreening(profile.screening).status != .refer {
            for se in cur.exercises {
                guard let ex = lib[se.exerciseId], !ex.isCardio, let t = se.target, !hurt.contains(ex.id), !next.contains(where: { $0.note.exerciseId == ex.id }), se.sets.contains(where: isHardSet) else { continue }
                let streak = missStreak(performances(exposures(finished: all, ex.id)), repLo: t.repLo, rir: t.rir)
                let rx = prescribe(RoutineExercise(id: se.id, exerciseId: ex.id, sets: t.sets, repLo: t.repLo, repHi: t.repHi, rir: t.rir, restSec: t.restSec), exercise: ex, sessions: all, profile: profile, now: now)
                if streak >= K.stallMisses { watch.append(ReviewNote(kind: .watch, text: "\(ex.name) has been stuck for \(streak) workouts. \(rx.reason)", exerciseId: ex.id)); continue }
                let order = switch rx.decision { case .addWeight: 0; case .deload, .backOff: 1; case .hold: 2; case .addReps: 3; case .start: 4 }
                next.append((ReviewNote(kind: .next, text: "\(ex.name) next time: \(lower(rx.reason))", exerciseId: ex.id), order))
            }
        }

        // Safety first, then at least one win and one next step if they exist, then fill.
        let out = Array(refer.prefix(3))
        var queues: [ReviewNote.Kind: ArraySlice<ReviewNote>] = [.win: wins[...], .watch: watch[...], .next: next.stableSorted { $0.order < $1.order }.map(\.note)[...]]
        var chosen: [ReviewNote] = []
        for q in [.win, .watch, .next, .win, .next, .next, .win, .watch] as [ReviewNote.Kind] {
            if out.count + chosen.count >= maxNotes { break }
            if let n = queues[q]?.popFirst() { chosen.append(n) }
        }
        func rank(_ k: ReviewNote.Kind) -> Int { switch k { case .refer: 0; case .win: 1; case .next: 2; case .watch: 3 } }
        return out + chosen.stableSorted { rank($0.kind) < rank($1.kind) }
    }
}
