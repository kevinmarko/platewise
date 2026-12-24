import Foundation

/// Ready-made routines: a split gives each day its main movement slots, then a weekly pass fills gaps in
/// muscle coverage, then sets are added until the time or the weekly caps are used up.
extension Coach {
    /// Throws when the health answers say see a clinician first, or are over 12 months old.
    public static func buildPlan(profile: Profile, library everything: [Exercise], now: Millis) throws -> Routine {
        let library = everything.filter { !$0.isCardio }
        let screening = assessScreening(profile.screening)
        if screening.status == .refer { throw CoachError.screeningRefer }
        if screeningIsOld(profile, now) { throw CoachError.screeningStale }
        let light = screening.maxEffort == .light
        // Imported exercises may lack muscle tags, and then nothing can be planned around them.
        // Sorted so the result does not depend on library order. Assisted moves run backwards (more weight is easier).
        let usable = library.filter { !$0.primary.isEmpty && isUsable($0, profile) && !isAssisted($0) && (!light || suitsLightStart($0)) }
            .stableSorted { a, b in
                let x = a.name.utf16.count, y = b.name.utf16.count
                return x != y ? x < y : idLess(a.id, b.id)
            }
        let pool = usable.map(Builder.Candidate.init)
        let cap = min(K.weeklySetCap, K.planCap(profile.goal), K.experienceCap(profile.experience), light ? K.lightCap : .infinity)
        var b = Builder(profile, pool, light: light, cap: cap, forceFull: false)
        b.fill()
        // A split day with nothing of its own to train is worse than full-body days.
        if profile.daysPerWeek > 3 && b.isOffFocus { b = Builder(profile, pool, light: light, cap: cap, forceFull: true); b.fill() }

        let id = "plan-\(String(int(now), radix: 36))"
        let days = b.days.enumerated().map { i, d in RoutineDay(id: "\(id)-d\(i + 1)", name: d.name, exercises: b.render(d.picks, prefix: "\(id)-d\(i + 1)-")) }
        let goalName = switch profile.goal { case .strength: "Strength"; case .muscle: "Muscle"; case .general: "General fitness" }
        return Routine(id: id, name: "\(goalName), \(profile.daysPerWeek) days a week", goal: profile.goal, coachId: profile.coachId, days: days, rationale: b.rationale(library: library, days: days), createdAt: now, updatedAt: now)
    }

    /// One build in progress. Picks and days are shared and changed in place.
    final class Builder {
        /// An exercise with the facts the passes ask for again and again.
        final class Candidate {
            let ex: Exercise, credit: [(muscle: Muscle, credit: Double)], ballistic: Bool, heavy: Bool, push: Bool, pull: Bool
            init(_ ex: Exercise) { self.ex = ex; credit = Coach.credit(ex); ballistic = isBallistic(ex); heavy = isHeavyLift(ex); push = isPush(ex); pull = isPull(ex) }
        }
        struct Slot { var pattern: Pattern; var muscle: Muscle?; var key = false }
        final class Pick {
            let c: Candidate, key: Bool
            var sets: Int
            init(_ c: Candidate, key: Bool = false, sets: Int = K.minSets) { self.c = c; self.key = key; self.sets = sets }
            var ex: Exercise { c.ex }
        }
        enum Kind { case full, upper, lower, push, pull }
        final class Day {
            let name: String, kind: Kind, base: [Slot]
            var picks: [Pick] = []
            init(_ name: String, _ kind: Kind, _ base: [Slot]) { self.name = name; self.kind = kind; self.base = base }
        }
        struct Tally { var sets: [Muscle: Double] = [:], direct: [Muscle: Double] = [:], freq: [Muscle: Int] = [:], uses: [String: Int] = [:], push = 0, pull = 0 }

        // MARK: Tables
        private static func slot(_ p: Pattern, key: Bool = false) -> Slot { Slot(pattern: p, muscle: p == .core ? .core : nil, key: key) }
        private static func main(_ p: Pattern) -> Slot { slot(p, key: true) }
        private static func iso(_ m: Muscle...) -> [Slot] { m.map { Slot(pattern: .isolation, muscle: $0) } }
        private static let full: [[Slot]] = [
            [main(.squat), main(.hPush), slot(.hPull), slot(.hinge), slot(.core)],
            [main(.hinge), main(.vPush), slot(.vPull), slot(.lunge), slot(.core)],
            [main(.squat), main(.hPush), slot(.vPull), slot(.hinge), slot(.core)],
        ]
        private static let fullTwoB: [Slot] = [main(.hinge), main(.hPush), slot(.vPull), slot(.lunge), slot(.vPush)]
        private enum Template {
            case upperA, upperB, upperC, lowerA, lowerB, lowerC, push, pull, pushB, pullB
            var day: Day {
                switch self {
                case .upperA: Day("Upper A", .upper, [main(.hPush), main(.hPull), slot(.vPush), slot(.vPull)])
                case .upperB: Day("Upper B", .upper, [main(.vPush), main(.vPull), slot(.hPush), slot(.hPull)])
                case .upperC: Day("Upper C", .upper, [main(.hPush), main(.vPull), slot(.hPull)] + iso(.shoulders))
                case .lowerA: Day("Lower A", .lower, [main(.squat), slot(.hinge), slot(.lunge), slot(.core)])
                case .lowerB: Day("Lower B", .lower, [main(.hinge), slot(.squat)] + iso(.calves) + [slot(.core)])
                case .lowerC: Day("Lower C", .lower, [main(.squat), slot(.hinge), slot(.core)] + iso(.calves))
                case .push: Day("Push", .push, [main(.hPush), slot(.vPush)] + iso(.triceps, .shoulders))
                case .pull: Day("Pull", .pull, [main(.hPull), slot(.vPull)] + iso(.biceps) + [slot(.core)])
                case .pushB: Day("Push B", .push, [main(.vPush), slot(.hPush)] + iso(.triceps, .chest))
                case .pullB: Day("Pull B", .pull, [main(.vPull), slot(.hPull)] + iso(.biceps) + [slot(.core)])
                }
            }
        }
        /// Every split trains each major muscle at least twice when time and equipment allow.
        private static func days(_ p: Profile, forceFull: Bool) -> [Day] {
            let n = min(6, max(1, p.daysPerWeek))
            if forceFull || n <= 3 {
                return zip(0..<n, ["A", "B", "C", "D", "E", "F"]).map { i, letter in Day("Full body \(letter)", .full, n == 2 && i == 1 ? fullTwoB : full[i % 3]) }
            }
            let split: [Template] = switch n {
            case 4: [.upperA, .lowerA, .upperB, .lowerB]
            case 5: [.upperA, .lowerA, .push, .pull, .lowerB]
            default: p.coachId == .muscle ? [.push, .pull, .lowerA, .pushB, .pullB, .lowerB] : [.upperA, .lowerA, .upperB, .lowerB, .upperC, .lowerC]
            }
            return split.map(\.day)
        }
        private static func focus(_ k: Kind) -> [Muscle] {
            switch k {
            case .full: K.majorMuscles
            case .upper: [.chest, .back, .lats, .shoulders, .biceps, .triceps, .core]
            case .lower: [.quads, .hamstrings, .glutes, .calves, .core]
            case .push: [.chest, .shoulders, .triceps, .core]
            case .pull: [.back, .lats, .biceps, .shoulders, .core]
            }
        }
        private static func compounds(_ k: Kind) -> [Pattern] {
            switch k {
            case .full: [.squat, .hinge, .lunge, .hPush, .vPush, .hPull, .vPull]
            case .upper: [.hPush, .vPush, .hPull, .vPull]
            case .lower: [.squat, .hinge, .lunge]
            case .push: [.hPush, .vPush]
            case .pull: [.hPull, .vPull]
            }
        }
        /// What to train instead when nothing usable exists for a movement.
        private static func alternatives(_ s: Slot) -> [Slot] {
            let instead: [Slot] = switch s.pattern {
            case .squat, .lunge: iso(.quads, .glutes)
            case .hinge: iso(.hamstrings, .glutes)
            case .hPush: iso(.chest, .triceps)
            case .vPush: iso(.shoulders)
            case .hPull: iso(.back, .lats, .biceps)
            case .vPull: iso(.lats, .back, .biceps)
            default: []
            }
            return [s] + instead
        }

        let p: Profile, pool: [Candidate], light: Bool, cap: Double, baseSets: Int, maxSets: Int, days: [Day], hasPush: Bool, hasPull: Bool
        private var fresh: Bool { p.experience == .new }
        init(_ p: Profile, _ pool: [Candidate], light: Bool, cap: Double, forceFull: Bool) {
            self.p = p; self.pool = pool; self.light = light; self.cap = cap
            baseSets = p.sessionMinutes <= 30 || light || p.experience == .new ? 2 : 3
            maxSets = light ? 2 : p.goal == .muscle && p.experience != .new ? 4 : 3
            days = Self.days(p, forceFull: forceFull)
            hasPush = pool.contains(where: \.push); hasPull = pool.contains(where: \.pull)
        }
        func fill() { basePass(); fillThin(); coveragePass(); volumePass(); evenPairs() }

        // MARK: Rendering
        /// Reps, effort and rest for one pick. The goal sets the range; the style shifts it.
        private func scheme(_ k: Pick) -> (lo: Int, hi: Int, rir: Int, rest: Int) {
            let ex = k.ex, short = p.coachId == .short
            let rir = light ? K.lightRir : max(fresh ? 3 : 0, K.styleRir(p.coachId))
            if ex.measure == .seconds { return (K.holdSeconds.0, K.holdSeconds.1, rir, short ? K.Rest.isolationShort : K.Rest.isolation) }
            let isoRest = short ? K.Rest.isolationShort : p.coachId == .strength ? K.Rest.isolationLong : K.Rest.isolation
            if light { return (K.lightReps.0, K.lightReps.1, rir, ex.compound ? K.Rest.isolationLong : isoRest) }
            if !ex.compound { return p.goal == .muscle ? (10, 15, rir, isoRest) : (8, 12, rir, isoRest) }
            let compoundRest = short ? K.Rest.supersetCompound : K.Rest.compound
            if ex.loading == .bodyweight { return (6, p.goal == .muscle ? 15 : 12, rir, compoundRest) }
            if k.key {
                if p.goal == .strength && k.c.heavy { return (K.hardReps.0 + (fresh ? 1 : 0), K.hardReps.1, rir, short ? K.Rest.heavyShort : K.Rest.heavy) }
                // Only lifts that need ramp-up sets get the long rest, so the time estimate and the logger agree.
                let rest = ex.loading == .barbell || (ex.loading == .stack && ex.pattern == .squat) ? K.Rest.heavyShort : compoundRest
                if p.coachId == .basics { return (8, 12, rir, rest) }
                return (6, p.coachId == .strength || p.goal == .strength ? 8 : 10, rir, rest)
            }
            return p.goal == .strength ? (6, 8, rir, compoundRest) : (8, 12, rir, compoundRest)
        }
        private static func clash(_ a: Exercise, _ b: Exercise) -> Bool {
            a.primary.contains { b.primary.contains($0) || b.secondary.contains($0) } || b.primary.contains(where: a.secondary.contains)
        }
        /// Training order: key lifts, other compounds, isolation, core. Short sessions pair what does not compete.
        private func ordered(_ picks: [Pick]) -> [(k: Pick, group: String?)] {
            func rank(_ k: Pick) -> Int { k.key ? 0 : k.ex.compound ? 1 : k.ex.pattern == .core ? 3 : 2 }
            var rest = (0...3).flatMap { r in picks.filter { rank($0) == r } }
            if p.coachId != .short { return rest.map { ($0, nil) } }
            var out: [(k: Pick, group: String?)] = []
            // The first lift stands alone while fresh, unless the day is so short that pairing is the point.
            if rest.count > 2 { out.append((rest.removeFirst(), nil)) }
            var groups = ["A", "B", "C", "D", "E", "F", "G", "H"][...]
            while !rest.isEmpty {
                let a = rest.removeFirst()
                guard let j = rest.firstIndex(where: { !Self.clash(a.ex, $0.ex) }), let group = groups.popFirst() else { out.append((a, nil)); continue }
                out.append((a, group)); out.append((rest.remove(at: j), group))
            }
            return out
        }
        func render(_ picks: [Pick], prefix: String = "") -> [RoutineExercise] {
            ordered(picks).enumerated().map { i, o in
                let s = scheme(o.k)
                return RoutineExercise(id: "\(prefix)e\(i + 1)", exerciseId: o.k.ex.id, sets: o.k.sets, repLo: s.lo, repHi: s.hi, rir: s.rir, restSec: s.rest, supersetGroup: o.group)
            }
        }
        private func minutes(_ picks: [Pick]) -> Int { estimateMinutes(render(picks)) }

        // MARK: Scoring
        private func tally() -> Tally {
            var t = Tally()
            for d in days {
                var seen = Set<Muscle>()
                for k in d.picks {
                    t.uses[k.ex.id, default: 0] += 1
                    if k.c.push { t.push += k.sets }
                    if k.c.pull { t.pull += k.sets }
                    for (m, w) in k.c.credit {
                        t.sets[m, default: 0] += w * Double(k.sets)
                        if w == 1 { t.direct[m, default: 0] += Double(k.sets) }
                        seen.insert(m)
                    }
                }
                for m in seen { t.freq[m, default: 0] += 1 }
            }
            return t
        }
        private func underCap(_ t: Tally, _ c: Candidate, _ sets: Int) -> Bool {
            let n = Double(sets)
            return c.credit.allSatisfy { m, w in (w < 1 || (t.direct[m] ?? 0) + n <= cap) && (t.sets[m] ?? 0) + w * n <= cap * K.totalCapFactor }
        }
        private static func trains(_ d: Day, _ m: Muscle) -> Bool { d.picks.contains { $0.ex.primary.contains(m) || $0.ex.secondary.contains(m) } }

        private func suits(_ c: Candidate, key: Bool) -> Double {
            let ex = c.ex, style = p.coachId
            var s = 0.0
            let heavy = style == .strength || p.goal == .strength, careful = fresh || light
            switch ex.loading {
            case .barbell: s += careful ? -3 : key ? (heavy ? 5 : style == .basics ? 0 : 3) : heavy ? 1 : style == .short ? -2 : 0
            case .stack: s += style == .muscle || style == .basics ? 2 : 1
            case .perHand, .single: s += style == .short ? 2 : 1.5
            case .bodyweight:
                s -= key ? 4 : ex.pattern == .core ? 0 : ex.pattern == .vPull && !careful ? -1 : 1.5
                // Without added load, difficulty has to come from the exercise itself.
                s -= 0.8 * Double(K.rank(p.experience) - K.rank(ex.minExperience))
            }
            if c.ballistic { s -= 3 } // power work, not the steady sets these routines count
            if ex.measure == .seconds && ex.pattern != .core { s -= 3 }
            if !ex.compound && ex.pattern != .core && ex.pattern != .isolation { s -= 4 } // e.g. a pullover in a pulldown slot
            if ex.unilateral == true { s -= style == .short ? 1.5 : 0.7 }
            // Well-known lifts tend to have other names; a mild nudge towards the staples.
            s += min(1, Double(ex.aliases?.count ?? 0) * 0.6) + min(1.2, Double(ex.secondary.count) * 0.25)
            return s
        }
        private func choose(_ d: Day, _ slot: Slot, _ t: Tally) -> Candidate? {
            var best: Candidate?, bestScore = -Double.infinity
            for c in pool where c.ex.pattern == slot.pattern {
                if let m = slot.muscle, !c.ex.primary.contains(m) { continue }
                if d.picks.contains(where: { $0.ex.id == c.ex.id }) || !underCap(t, c, K.minSets) { continue }
                // Beginners learn a lift by repeating it; everyone else gets variety.
                let uses = t.uses[c.ex.id] ?? 0
                var s = suits(c, key: slot.key) + Double(fresh ? 4 * min(1, uses) : -6 * min(9, uses))
                for (m, w) in c.credit where K.majorMuscles.contains(m) && (t.freq[m] ?? 0) < K.minFrequency && !Self.trains(d, m) { s += 0.8 * w }
                if s > bestScore + 1e-9 { best = c; bestScore = s }
            }
            return best
        }
        /// Slots a day may still take, beyond its base.
        private func optional(_ d: Day, as kind: Kind? = nil) -> [Slot] {
            let kind = kind ?? d.kind, twice = kind == .full ? 1 : 2
            func count(_ f: (Exercise) -> Bool) -> Int { d.picks.filter { f($0.ex) }.count }
            return Self.compounds(kind).filter { q in count { $0.pattern == q } < twice }.map { Self.slot($0) }
                + (count { $0.pattern == .core } < 1 ? [Self.slot(.core)] : [])
                + Self.focus(kind).filter { m in m != .core && count { $0.pattern == .isolation && $0.primary.contains(m) } < 1 }.flatMap { Self.iso($0) }
        }
        private func fits(_ picks: [Pick], slack: Double = 1) -> Bool { picks.count <= K.maxExercises && Double(minutes(picks)) <= Double(p.sessionMinutes) * slack }
        private static func short(_ t: Tally) -> [Muscle] { K.majorMuscles.filter { (t.freq[$0] ?? 0) < K.minFrequency } }
        private func balanced(_ t: Tally, _ c: Candidate, _ sets: Int) -> Bool {
            if c.push && hasPull { return t.push + sets - t.pull <= 3 }
            if c.pull && hasPush { return t.pull + sets - t.push <= 4 }
            return true
        }

        // MARK: Passes
        private func basePass() {
            // Short days cannot hold everything: a push that would run ahead of the pulls waits for the other slots.
            let quick = p.sessionMinutes <= 30
            var turns: [(Day, Slot)] = []
            for i in 0..<(days.map(\.base.count).max() ?? 0) { for d in days where i < d.base.count { turns.append((d, d.base[i])) } }
            let first = turns.count
            var i = 0
            while i < turns.count {
                let retry = i >= first, (d, slot) = turns[i], t = tally()
                i += 1
                for s in Self.alternatives(slot) {
                    guard let c = choose(d, s, t) else { continue }
                    if quick && !balanced(t, c, K.minSets) {
                        if retry { continue }
                        turns.append((d, slot)); break
                    }
                    let key = slot.key && !light && c.ex.compound && c.ex.loading != .bodyweight && !(p.coachId == .short && d.picks.contains(where: \.key))
                    let pick = Pick(c, key: key)
                    // Very short days still get two exercises if they come close.
                    if fits(d.picks + [pick], slack: d.picks.count < 2 ? 1.1 : 1) { d.picks.append(pick); break }
                }
            }
        }
        /// No day may be empty or a single exercise while something usable is left.
        private func fillThin() {
            for need in [1, 2] { for d in days where d.picks.count < need {
                let t = tally()
                let found = (optional(d) + optional(d, as: .full)).compactMap { choose(d, $0, t) }
                    .stableSorted { (t.uses[$0.ex.id] ?? 0) < (t.uses[$1.ex.id] ?? 0) }
                    .first { need == 1 || fits(d.picks + [Pick($0)]) }
                if let any = found ?? (need == 1 ? pool.first { underCap(t, $0, 1) } ?? pool.first : nil) { d.picks.append(Pick(any)) }
            } }
        }
        private func coveragePass() {
            for _ in 0..<40 {
                let t = tally(), miss = Self.short(t)
                if miss.isEmpty { return }
                var best: (d: Day, picks: [Pick], score: Double)?
                for d in days { for s in optional(d) {
                    guard let c = choose(d, s, t), balanced(t, c, K.minSets) else { continue }
                    let gain = c.credit.reduce(0.0) { n, x in n + (miss.contains(x.muscle) && !Self.trains(d, x.muscle) ? x.credit * ((t.freq[x.muscle] ?? 0) > 0 ? 1 : 1.5) : 0) }
                    if gain <= 0 { continue }
                    let add = Pick(c)
                    let score = gain - 0.001 * Double(minutes(d.picks)) - (fresh ? 0 : Double(t.uses[c.ex.id] ?? 0) * 0.2)
                    if let best, score <= best.score { continue }
                    if fits(d.picks + [add]) { best = (d, d.picks + [add], score); continue }
                    // Full day: trade something whose muscles stay covered without it.
                    for i in d.picks.indices.reversed() where i > 0 && !d.picks[i].key {
                        var swapped = d.picks
                        swapped.remove(at: i); swapped.append(add)
                        if !fits(swapped) { continue }
                        let old = d.picks
                        d.picks = swapped
                        let after = Self.short(tally())
                        d.picks = old
                        if after.count < miss.count && after.allSatisfy(miss.contains) { best = (d, swapped, score - 0.5); break }
                    }
                } }
                guard let best else { return }
                best.d.picks = best.picks
            }
        }
        private func volumePass() {
            enum Move { case addSet(Pick), addPick(Day, Pick) }
            for _ in 0..<160 {
                let t = tally()
                func value(_ c: Candidate) -> Double {
                    c.credit.reduce(0.0) { n, x in
                        guard K.majorMuscles.contains(x.muscle) else { return n }
                        let room = max(0, 1 - (t.sets[x.muscle] ?? 0) / (cap * K.totalCapFactor))
                        // Presses and rows already work the arms, so they wait their turn for extra sets.
                        return n + (x.muscle == .biceps || x.muscle == .triceps ? 0.6 : 1) * x.credit * (room * room)
                    }
                }
                var best: (move: Move, score: Double, phase: Int)?
                func offer(_ phase: Int, _ score: Double, _ move: Move) {
                    guard score > 0 else { return }
                    if let b = best, phase > b.phase || (phase == b.phase && score <= b.score + 1e-9) { return }
                    best = (move, score, phase)
                }
                for d in days {
                    let free = p.sessionMinutes - minutes(d.picks)
                    if free < 1 { continue }
                    for k in d.picks where k.sets < maxSets && underCap(t, k.c, 1) && balanced(t, k.c, 1) {
                        k.sets += 1
                        let ok = fits(d.picks)
                        k.sets -= 1
                        if ok { offer(k.sets < baseSets ? 0 : 2, value(k.c) + (k.key ? 0.3 : 0), .addSet(k)) }
                    }
                    if best?.phase == 0 && d.picks.contains(where: { $0.sets < baseSets && underCap(t, $0.c, 1) }) { continue }
                    for s in optional(d) {
                        guard let c = choose(d, s, t), balanced(t, c, K.minSets), c.ex.measure != .seconds || c.ex.pattern == .core else { continue }
                        let add = Pick(c)
                        if fits(d.picks + [add]) { offer(1, value(c) * ((t.uses[c.ex.id] ?? 0) > 0 && !fresh ? 0.5 : 1) + 0.02 * Double(free) / Double(p.sessionMinutes), .addPick(d, add)) }
                    }
                }
                switch best?.move {
                case nil: return
                case .addSet(let k): k.sets += 1
                case .addPick(let d, let k): d.picks.append(k)
                }
            }
        }
        /// Paired exercises get the same number of sets, so a pair ends together.
        private func evenPairs() {
            for d in days {
                let o = ordered(d.picks)
                for a in o { for b in o where a.group != nil && a.group == b.group && a.k.sets < b.k.sets {
                    let was = a.k.sets, allowed = underCap(tally(), a.k.c, b.k.sets - was)
                    a.k.sets = b.k.sets
                    if !allowed || !fits(d.picks) { a.k.sets = was; b.k.sets = was }
                } }
            }
        }
        /// Some day ended up with nothing that belongs to its focus, or with something that does not.
        var isOffFocus: Bool {
            days.contains { d in
                let focus = Self.focus(d.kind)
                return d.picks.count < 2
                    || !d.picks.contains { $0.ex.pattern != .core && $0.ex.primary.contains { $0 != .core && focus.contains($0) } }
                    || d.picks.contains { $0.ex.pattern != .core && !$0.ex.primary.contains(where: focus.contains) && !Self.compounds(d.kind).contains($0.ex.pattern) }
            }
        }

        // MARK: Reasons
        func rationale(library: [Exercise], days shown: [RoutineDay]) -> [String] {
            let t = tally(), low = Self.short(t)
            let names = days.map { d in switch d.kind { case .full: "full-body"; case .upper: "upper-body"; case .lower: "lower-body"; case .push: "push"; case .pull: "pull" } }.uniqued()
            var out = ["\(p.daysPerWeek) days a week suits \(list(names)) workouts, \(low.isEmpty ? "so every major muscle gets trained at least twice" : "and most muscles get trained at least twice")."]

            let exercises = shown.flatMap(\.exercises)
            if light { out.append("Your health check asks for a light start, so sets are few, reps are \(K.lightReps.0) or more, and you stop with about \(K.lightRir) left.") }
            else if let key = exercises.min(by: { $0.repHi < $1.repHi }) {
                if p.goal == .strength && key.repHi > K.hardReps.1 { out.append("Without weights heavy enough for low reps, your main lifts use \(key.repLo) to \(key.repHi) reps and you stop with about \(key.rir) left.") }
                else {
                    let goal = switch p.goal { case .strength: "For strength"; case .muscle: "For muscle"; case .general: "For general fitness" }
                    let tail = switch p.coachId {
                    case .strength: "Main lifts come first, with long rests."
                    case .muscle: "Fill the range first, then the weight goes up."
                    case .basics: "Good form comes before more weight."
                    case .short: exercises.contains { $0.supersetGroup != nil } ? "Exercises that do not compete are paired, so you wait less." : "Rests are short to save time."
                    }
                    out.append("\(goal), the heaviest lifts use \(key.repLo) to \(key.repHi) reps and you stop with about \(key.rir) left. \(tail)")
                }
            }

            // Name gaps plainly, with what would close them.
            func direct(_ m: Muscle, _ by: (Exercise) -> Bool) -> Bool { library.contains { $0.primary.contains(m) && by($0) } }
            let noneLeft = low.filter { m in !pool.contains { $0.ex.primary.contains(m) } }
            let byLimit = noneLeft.filter { direct($0) { owns($0, p.equipment) } }
            let byGear = noneLeft.filter { !byLimit.contains($0) }
            let byTime = low.filter { !noneLeft.contains($0) }
            if !byGear.isEmpty {
                let fixes: [(Equipment, String)] = [(.pullupBar, "a pull-up bar"), (.band, "a band"), (.dumbbell, "dumbbells"), (.cable, "a cable station")]
                let fix = fixes.first { q, _ in !p.equipment.contains(q) && byGear.contains { direct($0) { owns($0, p.equipment + [q]) && !$0.stresses.contains(where: p.limitations.contains) } } }
                out.append("Your equipment does not cover \(list(byGear.map(words))) well\(fix.map { "; adding \($0.1) would fix most of that" } ?? "").")
            }
            if !p.limitations.isEmpty {
                let gone = Self.compounds(.full).filter { q in !pool.contains { $0.ex.pattern == q } && library.contains { $0.pattern == q && owns($0, p.equipment) } }
                var gaps: [String] = []
                if !gone.isEmpty { gaps.append("no \(list(gone.map(Self.plural), "or"))") }
                if !byLimit.isEmpty { gaps.append("little or no direct work for your \(list(byLimit.map(words)))") }
                out.append("I left out exercises marked as hard on your \(list(p.limitations.map(words)))\(gaps.isEmpty ? "" : ", which leaves \(list(gaps))").")
            }
            if !byTime.isEmpty { out.append("With \(p.sessionMinutes) minutes a workout there is not enough room to train \(list(byTime.map(words))) twice a week; a longer workout would help.") }
            if out.count < 5 { out.append("No muscle gets more than \(plain(K.majorMuscles.map { t.direct[$0] ?? 0 }.max() ?? 0)) direct sets a week, which leaves you room to recover.") }
            return Array(out.prefix(5))
        }
        private static func plural(_ q: Pattern) -> String {
            switch q {
            case .squat: "squats"; case .hinge: "deadlift or bridge moves"; case .lunge: "lunges"; case .hPush: "chest presses"; case .vPush: "overhead presses"; case .hPull: "rows"; case .vPull: "pulldowns or pull-ups"
            default: q.label.lowercased()
            }
        }
    }
}
