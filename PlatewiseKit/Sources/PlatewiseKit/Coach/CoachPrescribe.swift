import Foundation

extension Coach {
    /// Weight that should allow reps + rir, from a set done at another rep count (Epley).
    private static func convert(_ kg: Double, _ reps: Int, _ rir: Int, to toReps: Int, _ toRir: Int) -> Double {
        (kg * (1 + Double(min(20, reps + rir)) / 30)) / (1 + Double(min(20, toReps + toRir)) / 30)
    }
    private static func clamp(_ v: Int, _ lo: Int, _ hi: Int) -> Int { min(hi, max(lo, v)) }

    /// The weight typed into the routine, while it is newer than the last finished workout with this exercise.
    public static func typedWeight(_ re: RoutineExercise, sessions: [Session]) -> Double? {
        guard let kg = re.weightKg, let typedAt = re.weightSetAt else { return nil }
        let logged = exposures(sessions, re.exerciseId).first.flatMap { last in sessions.first { $0.id == last.sessionId }?.endedAt }
        return typedAt > (logged ?? 0) ? kg : nil
    }

    /// sessions = finished sessions, newest first (everywhere below).
    public static func prescribe(_ re: RoutineExercise, exercise ex: Exercise, sessions: [Session], profile: Profile, now: Millis) -> Prescription {
        if ex.isCardio { return prescribeCardio(re, exercise: ex, sessions: sessions, profile: profile, now: now) }
        let screening = assessScreening(profile.screening)
        let n = max(1, re.sets), lo = re.repLo, hi = max(re.repLo, re.repHi)
        let rir = screening.maxEffort == .light ? max(re.rir, K.lightRir) : re.rir
        let timed = ex.measure == .seconds
        let unitWord = timed ? "seconds" : "reps"
        let stepReps = timed ? K.secondsStep : 1
        let over = timed ? K.overSeconds : K.overReps
        let oneMore = timed ? "\(stepReps) more seconds per set" : "one more rep per set"
        let name = lower(ex.name)
        func w(_ kg: Double) -> String { loadText(kg, ex, profile.unit) }
        func keepAndGet(_ kg: Double, _ more: String) -> String { "so keep \(w(kg)) and get \(more)." }
        func goesTo(_ kg: Double) -> String { "so the weight goes to \(w(kg))." }
        func flat(_ r: Int, _ count: Int? = nil) -> [Int] { Array(repeating: r, count: count ?? n) }
        func perSet(_ f: (Int) -> Int) -> [Int] { (0..<n).map(f) }
        var heldBack: Double?
        func out(_ d: Decision, _ kg: Double?, _ reps: [Int], _ reason: String, rir r: Int? = nil) -> Prescription {
            var kg = kg, reason = reason, held = heldBack
            // Never suggest a weight that cannot be loaded here.
            if let asked = kg, asked > 0, !canBuild(asked, ex, profile) {
                let fit = fitLoad(asked, ex, profile)
                if fit > asked && (d == .backOff || d == .deload) {
                    // Easing off must never end up heavier.
                    kg = nil
                    reason += " The lightest you can load here is \(w(fit)), which is more, so swap this exercise while you are here."
                } else {
                    if fit < asked { held = max(held ?? 0, asked) }
                    kg = fit
                    reason += " You can’t load \(w(asked)) here, so use \(w(fit))."
                }
            }
            return Prescription(weightKg: kg, reps: reps, rir: r ?? rir, decision: d, reason: reason, heldBackKg: held.flatMap { $0 > (kg ?? 0) ? $0 : nil })
        }

        let all = exposures(sessions, ex.id)
        // A loaded lift logged at 0 means the weight was never entered, so it says nothing about load.
        let countsAtZero = ex.loading == .bodyweight || isAssisted(ex)
        var perf = performances(all).filter { $0.weightKg > 0 || countsAtZero }
        // A day held back only by what another place had does not pull this one down.
        if let i = perf.firstIndex(where: { e in e.heldBack.map { !canBuild($0, ex, profile) } ?? true }) { perf.removeFirst(i) }
        // Carried forward, so a place with heavier weights picks up where you were.
        if let h = perf.first?.heldBack, !canBuild(h, ex, profile) { heldBack = h }
        let hurtNow = all.first?.pain == true
        // A number you typed is your own choice, not a suggestion. Pain and a deload week still come first.
        if !hurtNow, (profile.deloadUntil ?? 0) <= now, let typed = typedWeight(re, sessions: sessions) {
            heldBack = nil
            return out(.start, typed, flat(lo), "You set \(w(typed)) in your routine, so start there.")
        }
        // Suggestions switched off: repeat last time exactly, with no advice about load. A pain flag still counts.
        if profile.suggestWeights == false, !hurtNow, let sets = perf.first?.sets, let first = sets.first, let end = sets.last {
            return out(.hold, first.weightKg, perSet { $0 < sets.count ? sets[$0].reps : end.reps }, "Same as last time. Weight suggestions are off.")
        }
        let deloading = (profile.deloadUntil ?? 0) > now
        let deloadSets = max(1, roundInt(Double(n) * K.Deload.sets))
        let deloadSetsText = deloadSets == 1 ? "one set" : "\(deloadSets) sets"
        let deloadRir = max(rir, K.Deload.rir), easyRir = max(rir, K.lightRir)
        let painCount = all.filter { $0.pain && now - $0.at <= K.painWindow }.count

        guard let last = perf.first, let lead = last.atBase.first, let newest = all.first else {
            // Nothing to choose for a pure bodyweight move, so it starts at zero added load.
            let start: Double? = ex.loading == .bodyweight ? 0 : nil
            let reps = flat(lo, deloading ? deloadSets : n)
            if hurtNow { return out(.start, start, reps, "You flagged pain on \(name) last time, so start very light, stop if it returns, and see a professional if it does.", rir: deloadRir) }
            let how = ex.loading == .bodyweight ? "aim for \(lo) to \(hi) \(unitWord) per set" : timed ? "pick a weight you could hold a little longer than \(lo) seconds" : "pick a weight you could lift about \(lo + (deloading ? deloadRir : rir)) times"
            let known = all.contains { !$0.sets.isEmpty } ? "No weight is logged for \(name) yet" : "This is your first \(name) here"
            return out(.start, start, reps, "\(known), so \(how)\(ex.loading == .bodyweight || timed ? "" : ", and stop at \(lo)").", rir: deloading ? deloadRir : rir)
        }
        let gap = int(((now - newest.at) / dayMs).rounded(.down))
        let done = last.atBase.map(\.reps)
        let weakest = done.min() ?? lead.reps
        let lastRir = last.rir ?? rir

        // Counterweight moves: easier means more weight, progress means less.
        if isAssisted(ex) {
            let base = last.weightKg
            let did = "\(setsText(done, base, ex, profile.unit)) of help"
            func help(_ kg: Double) -> String { "\(w(kg)) of help" }
            let more = base > 0 ? nextUp(base, ex, profile) : base, less = lighter(base, 0.01, ex, profile)
            if deloading { return out(.deload, more, flat(lo, deloadSets), "This is a deload week, so use \(help(more)) for \(deloadSetsText) and keep it easy.", rir: deloadRir) }
            if hurtNow {
                return painCount >= K.painSessions
                    ? out(.backOff, more, [max(1, roundInt(Double(lo) * 0.6))], "You flagged pain on \(name) in \(painCount) recent workouts, so swap it for another exercise and see a professional before you do it again; the one easy set here is optional.", rir: easyRir)
                    : out(.backOff, more, flat(lo), "You flagged pain last time, so use \(help(more)), stop if it returns, and see a professional if it does.", rir: easyRir)
            }
            if gap > K.layoffDays { return out(.backOff, more, flat(lo), "It has been \(gap) days since your last \(name), so take \(help(more)) and build back.") }
            func keep(_ up: Int) -> [Int] { perSet { clamp(($0 < done.count ? done[$0] : weakest) + up, lo, hi) } }
            if missed(last, repLo: lo, rir: lastRir) || done.count < min(last.planned, n) { return out(.hold, base, keep(0), "You did \(did), so repeat that before taking any away.") }
            let easy = last.atBase.allSatisfy { $0.rir.map { $0 >= lastRir - K.rirSlack } ?? true }
            if done.contains(where: { $0 < hi }) { return out(.addReps, base, keep(1), "You did \(did), so keep it there and get \(oneMore).") }
            if !easy || less >= base || screening.status == .refer { return out(.hold, base, keep(0), "You did \(did), so repeat it until it feels steadier.") }
            return out(.addWeight, less, flat(lo), "You did \(did), the top of your range, so take only \(help(less)) this time.")
        }

        let base = isBand(ex) ? 0 : last.weightKg
        let loaded = base > 0
        /// Reps a set is worth at the base weight, so a heavier set with fewer reps is not read as a shortfall.
        func worth(_ s: SetLog) -> Int {
            guard loaded, !timed, ex.loading != .bodyweight else { return s.reps }
            return max(s.reps, int((((s.weightKg / base) * (1 + Double(s.reps) / 30) - 1) * 30 + 1e-6).rounded(.down)))
        }
        func prev(_ i: Int) -> Int { i < last.atLeast.count ? worth(last.atLeast[i]) : weakest }
        var runs: [(kg: Double, reps: [Int])] = []
        for s in last.sets {
            if let r = runs.last, isBand(ex) || abs(r.kg - s.weightKg) < 0.05 { runs[runs.count - 1].reps.append(s.reps) } else { runs.append((s.weightKg, [s.reps])) }
        }
        let fact = list(runs.map { setsText($0.reps, $0.kg, ex, profile.unit) }, "then")
        if heldBack == nil && loaded && base > fitLoad(base, ex, profile) + 0.05 { heldBack = base }

        let few = max(1, roundInt(Double(loaded ? lo : min(lo, weakest)) * 0.6))
        if hurtNow && painCount >= K.painSessions {
            // The advice is to stop, so what is filled in is one clearly lighter set that can be skipped.
            // Measured from the last pain-free weight, so repeat flags do not keep halving it.
            let ref = perf.first { !$0.pain }?.weightKg ?? perf.filter { now - $0.at <= K.painWindow }.map(\.weightKg).reduce(base, max)
            let kg = loaded ? min(base, lighter(max(ref, base), K.painBackOff, ex, profile)) : 0
            return out(.backOff, kg, [few], "You flagged pain on \(name) in \(painCount) recent workouts, so swap it and see a professional before you load it again; the one light set\(loaded ? " at \(w(kg))" : "") here is optional.", rir: easyRir)
        }
        if deloading {
            let kg = lighter(base, K.Deload.load, ex, profile)
            let why = hurtNow ? "You flagged pain on \(name) last time and this is a deload week" : "This is a deload week"
            let change = kg < base ? "drop from \(w(base)) to \(w(kg))" : loaded ? "stay at \(w(base)), already the lightest," : "keep it easy"
            return out(.deload, kg, flat(loaded ? lo : min(lo, weakest), deloadSets), "\(why), so \(change) for \(deloadSetsText)\(hurtNow ? ", and stop if it hurts" : " and leave plenty in reserve").", rir: deloadRir)
        }
        if hurtNow {
            let kg = lighter(base, K.backOff, ex, profile)
            let drop = kg < base, reps = drop ? lo : few
            return out(.backOff, kg, flat(reps), "You flagged pain\(loaded ? " at \(w(base))" : " on \(name)") last time, so \(drop ? "go lighter at \(w(kg))" : "do only \(reps) easy \(unitWord) per set"), stop if it returns, and see a professional if it does.", rir: easyRir)
        }
        if gap > K.layoffDays {
            let cut = gap > K.halfYearDays ? K.halfYearBackOff : gap > K.longLayoffDays ? K.longLayoffBackOff : K.backOff
            let kg = lighter(base, cut, ex, profile)
            let eased = max(1, min(lo, roundInt(Double(weakest) * (1 - cut))))
            let since = "It has been \(gap) days since your last \(name), so"
            return out(.backOff, kg, flat(loaded ? lo : eased),
                       kg < base ? "\(since) start at \(w(kg)) instead of \(w(base)) and build back." : "\(since) \(loaded ? "stay at \(w(base)), already the lightest, and do \(lo) \(unitWord) per set" : "ease back in with \(eased) \(unitWord) per set").")
        }

        // Last time's weight is not one you can load here.
        if loaded && !canBuild(base, ex, profile) {
            let kg = fitLoad(base, ex, profile)
            if kg > base {
                return out(.hold, kg, flat(lo), "You did \(fact), but the lightest you can load here is \(w(kg)), so start with \(lo) \(unitWord) and stop if that is too heavy.")
            }
            // A lighter weight is worth more reps at the same effort.
            let reps = perSet { i in
                if timed { return clamp(prev(i), lo, hi) }
                return clamp(int((((base / kg) * (1 + Double(prev(i) + lastRir) / 30) - 1) * 30 - Double(rir) + 1e-6).rounded(.down)), lo, hi)
            }
            return out(.hold, kg, reps, "You did \(fact), but you can’t load \(w(base)) here, so use \(w(kg))\(reps.contains { $0 > weakest } ? " for more \(unitWord)" : "").")
        }

        // The routine changed since last time: judge last time by its own target, then translate.
        let t = last.target
        let rangeChanged = t.map { $0.repLo != lo || $0.repHi != hi } ?? true
        let tooHeavy = rangeChanged && (t != nil ? done.contains { $0 < lo } : done.allSatisfy { $0 < lo })
        let tooLight = rangeChanged && done.allSatisfy { $0 > hi }
        let eased = rir - lastRir >= 2
        if (tooHeavy || tooLight || eased) && loaded && !timed && ex.loading != .bodyweight {
            let ideal = convert(base, lead.reps, lead.rir ?? lastRir, to: lo, rir)
            if tooLight && !eased && screening.status != .refer {
                let kg = snapLoad(min(ideal, base * (1 + K.maxIncrease)), ex, profile, down: true)
                if kg > base + 0.05 { return out(.addWeight, kg, flat(lo), "Your target moved to \(lo) to \(hi) reps and you did \(fact), \(goesTo(kg))") }
            } else if !tooLight || eased {
                let snapped = snapLoad(ideal, ex, profile, down: true)
                let kg = min(base, snapped == 0 ? base : snapped), bar = barFor(ex, profile)
                let what = eased && !tooHeavy ? "Your routine now leaves \(rir) reps in reserve" : "Your target is now \(lo) to \(hi) reps"
                let light = kg < base - 0.05 && !(base >= bar && kg < bar - 0.05) && kg > 0
                return light
                    ? out(.backOff, kg, flat(lo), "\(what) and last time was \(fact), so \(w(kg)) fits better.")
                    : out(.hold, base, flat(lo), "\(what) and last time was \(fact), so stay at \(w(base)) and start from \(lo).")
            }
        } else if tooHeavy && (timed || !loaded) {
            let kg = loaded ? lighter(base, K.backOff, ex, profile) : base
            return out(kg < base ? .backOff : .hold, kg, perSet { kg < base ? lo : clamp(prev($0) + stepReps, 1, lo) },
                       "Your target is now \(lo) to \(hi) \(unitWord) and last time was \(fact), so \(kg < base ? "take \(w(kg))" : "work up to it").")
        }

        // Far short on the first set: the weight was wrong, so there is no point trying it again.
        let ownLo = t?.repLo ?? lo
        if loaded && last.met && weakest < ownLo {
            // A short, easy set was all that was asked for (after pain), so it is no evidence against the weight.
            return out(.hold, base, flat(lo), "You did \(fact) as planned, so keep \(w(base)) and go back to sets of \(lo).")
        }
        if loaded && lead.reps <= ownLo - (timed ? 2 * K.secondsStep : K.farShortReps) {
            let fit = timed || ex.loading == .bodyweight ? base : convert(base, lead.reps, lead.rir ?? 0, to: lo, rir)
            let kg = min(lighter(base, K.backOff, ex, profile), max(snapLoad(fit, ex, profile, down: true), lighter(base, K.farShortMaxCut, ex, profile)))
            let short = "Your first set was \(setsText([lead.reps], base, ex, profile.unit)), well short of \(ownLo)"
            return kg < base - 0.05
                ? out(.backOff, kg, flat(lo), "\(short), so drop to \(w(kg)) and build up from there.")
                : out(.hold, base, flat(lo), "\(short), and \(w(base)) is already the lightest, so swap it for an easier exercise if it feels the same.")
        }

        let before = perf.count > 1 ? perf[1] : nil
        let sameBefore = before.map { abs($0.weightKg - base) < 0.05 } ?? false
        // Effort alone holds the weight once; hitting every prescribed rep twice outranks it.
        let metTwice = last.met && before?.met == true && sameBefore && weakest >= ownLo
        if !metTwice && missed(last, repLo: lo, rir: lastRir) {
            let streak = missStreak(perf, repLo: lo, rir: lastRir)
            let below = weakest < ownLo
            let what = below ? "You got \(fact), short of \(ownLo)" : "You did \(fact) with \(lead.rir ?? 0) in reserve, harder than planned"
            if streak >= K.resetMisses && loaded {
                let kg = lighter(base, K.backOff, ex, profile)
                if kg < base { return out(.backOff, kg, flat(lo), "That is \(streak) tough workouts in a row at about \(w(base)), so drop to \(w(kg)) and build back past it.") }
            }
            let reps = perSet { i in
                let p = prev(i)
                return loaded ? clamp(p, lo, hi) : clamp(p + (p < lo ? stepReps : 0), 1, max(lo, min(hi, p)))
            }
            let advice = !loaded && below ? "try an easier version, or add \(timed ? "a few seconds" : "a rep") to each set"
                : streak >= K.stallMisses ? "\(loaded ? "stay at \(w(base))" : "keep it the same"); that is \(streak) times in a row, so rest longer between sets"
                : "repeat \(loaded ? w(base) : "that") before adding anything"
            return out(.hold, base, reps, "\(what), so \(advice).")
        }

        let need = min(last.planned, n)
        func plus(_ most: Int) -> [Int] { perSet { clamp(prev($0) + ($0 < last.atLeast.count ? stepReps : 0), lo, most) } }
        func again() -> [Int] { perSet { clamp(prev($0), lo, hi) } }

        if last.atLeast.count < need {
            let why = last.changedWeight ? "You changed weight partway and ended up with \(fact)" : "You finished \(last.atLeast.count) of \(last.planned) sets last time"
            return out(.hold, base, again(), "\(why), so \(loaded ? "use \(w(base))" : "keep it the same") for all \(n) sets before moving up.")
        }
        if !last.atLeast.allSatisfy({ worth($0) >= hi }) { return out(.addReps, base, plus(hi), "You did \(fact), \(keepAndGet(base, oneMore))") }

        // Top of the range everywhere. Effort can veto the jump once; reps win if it happens again.
        let topTwice = sameBefore && (before.map { $0.atLeast.count >= need && $0.atLeast.allSatisfy { $0.reps >= hi } } ?? false)
        if let hardest = last.atLeast.compactMap(\.rir).min(), hardest < lastRir - K.rirSlack, !topTwice {
            return out(.hold, base, again(), "You did \(fact) but with only \(hardest) in reserve, so repeat \(loaded ? w(base) : "that") until it feels steadier.")
        }
        if screening.status == .refer { return out(.hold, base, again(), "You did \(fact), and \(loaded ? "the weight stays at \(w(base))" : "it stays the same") until a clinician has cleared you to do more.") }

        let beyond = last.atLeast.allSatisfy { $0.reps >= hi + over }
        if !loaded {
            return beyond
                ? out(.hold, 0, flat(hi + over), "You did \(fact), past the top of the range, so \(isBand(ex) ? "move to a thicker band" : "pick a harder version or add a little weight").")
                : out(.addReps, 0, plus(hi + over), "You did \(fact), \(keepAndGet(0, oneMore))")
        }
        let next = nextUp(base, ex, profile)
        // With listed weights there may be nothing heavier, or only something much heavier.
        let listed = ownedLoads(ex, profile) != nil
        if listed && next <= base + 0.01 {
            let top = "You did \(fact) and \(w(base)) is the heaviest you can load here"
            return beyond
                ? out(.hold, base, flat(hi + over), "\(top), so pick a harder version to keep progressing.")
                : out(.addReps, base, plus(hi + over), "\(top), \(keepAndGet(base, oneMore))")
        }
        if listed && next - base > toKg(1.5 * weightStep(profile.unit, ex), profile.unit) && next > base * (1 + K.maxIncrease) + 0.01 {
            // A gap wider than the usual step: move only once the bottom of the range is within reach (Epley), or at twice the top.
            let reach = timed || (base * (1 + Double(weakest + lastRir) / 30) / next - 1) * 30 - Double(rir) >= Double(lo - K.farShortReps)
            return beyond && (reach || weakest >= 2 * hi)
                ? out(.addWeight, next, flat(lo), "You did \(fact), so the weight goes to \(w(next)), a big step up but the next you can load here.")
                : out(.addReps, base, plus(max(hi + over, 2 * hi)), "You did \(fact), but the next you can load here is \(w(next)), a big jump, \(keepAndGet(base, oneMore))")
        }
        if next > base * (1 + K.maxIncrease) + 0.01 && !beyond {
            return out(.addReps, base, plus(hi + over), "You did \(fact), but \(w(next)) is a big jump, \(keepAndGet(base, "\(oneMore) first"))")
        }
        return out(.addWeight, next, flat(lo), "You did \(fact), the top of your range, \(goesTo(next))")
    }
}
