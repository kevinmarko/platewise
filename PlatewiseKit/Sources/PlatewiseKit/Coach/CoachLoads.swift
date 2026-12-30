import Foundation

/// Loadable weights. Works in display units, because that is what is stamped on the plates.
extension Coach {
    private static let eps = 0.02
    private static func show(_ kg: Double, _ p: Profile) -> Double { p.unit == .kg ? kg : kg / kgPerLb }

    private static func smallestPlate(_ p: Profile) -> Double {
        let least = fromKg(p.smallestPlateKg, p.unit), all = plateSizes(p.unit)
        return all.last { $0 >= least - 0.01 } ?? all.first ?? 1
    }
    /// Smallest normal increase, display units.
    static func loadStep(_ ex: Exercise, _ p: Profile) -> Double {
        if ex.loading == .barbell { return 2 * smallestPlate(p) }
        if isKettlebell(ex) { return p.unit == .lb ? 9 : 4 }
        if ex.loading == .perHand { return p.unit == .lb ? 5 : 2 }
        return p.unit == .lb ? 5 : 2.5
    }
    /// Nearest loadable display value at or beyond v in one direction.
    private static func seek(_ v: Double, _ ex: Exercise, _ p: Profile, up: Bool) -> Double {
        let step = loadStep(ex, p)
        if let own = ownedLoads(ex, p), covers(v, own, ex) { return up ? own.first { $0 >= v - eps } ?? own.last ?? 0 : own.last { $0 <= v + eps } ?? 0 }
        if isKettlebell(ex) {
            let bells = K.bells(p.unit), top = bells.last ?? 0
            if v > top + eps { let n = (v - top) / step; return top + (up ? (n - 1e-3).rounded(.up) : (n + 1e-3).rounded(.down)) * step }
            return up ? bells.first { $0 >= v - eps } ?? top : bells.last { $0 <= v + eps } ?? 0
        }
        let bar = show(barFor(ex, p), p)
        if bar == 0 || v < bar - eps {
            let n = up ? (v / step - 1e-3).rounded(.up) : (v / step + 1e-3).rounded(.down)
            let out = max(0, n * step)
            return bar != 0 && out > bar ? bar : out
        }
        // 0.5 kg plates mix with 1.25s, so the grid is finer than 2 x plate and some points on it cannot be built.
        let grid = smallestPlate(p) == 0.5 ? 0.5 : step
        var n = up ? ((v - bar) / grid - 1e-3).rounded(.up) : ((v - bar) / grid + 1e-3).rounded(.down)
        var tries = 0 // the web app would search forever if no plate were small enough
        while n > 0, tries < 200, platesPerSide(totalKg: toKg(bar + n * grid, p.unit), barKg: p.barKg, unit: p.unit, smallestKg: p.smallestPlateKg, largestFirstOnly: true).leftover > eps { n += up ? 1 : -1; tries += 1 }
        return bar + max(0, n) * grid
    }
    static func isLoadable(_ kg: Double, _ ex: Exercise, _ p: Profile) -> Bool {
        let v = show(kg, p)
        return abs(seek(v, ex, p, up: false) - v) < 0.06 || abs(seek(v, ex, p, up: true) - v) < 0.06
    }
    static func snapLoad(_ kg: Double, _ ex: Exercise, _ p: Profile, down: Bool = false) -> Double {
        let v = show(kg, p), lo = seek(v, ex, p, up: false)
        if down { return toKg(lo, p.unit) }
        let hi = seek(v, ex, p, up: true)
        return toKg(hi - v < v - lo ? hi : lo, p.unit)
    }
    /// The next weight up that can be loaded. From an off-grid weight, at least half a step, so the change is real.
    static func nextUp(_ kg: Double, _ ex: Exercise, _ p: Profile) -> Double {
        let step = loadStep(ex, p)
        // The next one there is; the same weight back when there is nothing heavier.
        if let own = ownedLoads(ex, p), covers(show(kg, p), own, ex) { return own.first { $0 > show(kg, p) + 0.06 }.map { toKg($0, p.unit) } ?? kg }
        let gap = !isKettlebell(ex) && isLoadable(kg, ex, p) ? step : step / 2
        return toKg(seek(show(kg, p) + gap - eps, ex, p, up: true), p.unit)
    }
    /// About `frac` lighter, always a real step down, never under one step (or the empty bar).
    static func lighter(_ kg: Double, _ frac: Double, _ ex: Exercise, _ p: Profile) -> Double {
        if kg <= 0 { return 0 }
        let bar = barFor(ex, p), step = loadStep(ex, p)
        let least = ownedLoads(ex, p)?.first ?? (isKettlebell(ex) ? K.bells(p.unit).first ?? step : step)
        let floor = ex.loading == .bodyweight ? 0 : bar != 0 && kg >= bar - 0.02 ? bar : toKg(least, p.unit)
        var out = snapLoad(kg * (1 - frac), ex, p)
        if out > kg - 1e-6 { out = toKg(seek(show(kg, p) - min(least, step) / 2, ex, p, up: false), p.unit) }
        return min(kg, max(floor, out))
    }

    /// Ramp-up sets for heavy barbell and machine compounds.
    public static func warmupSets(workingKg: Double, exercise ex: Exercise, profile: Profile) -> [WarmupSet] {
        // On an assisted machine the number is help, so a share of it would be harder than the work itself.
        guard ex.compound, ex.measure == .reps, ex.loading == .barbell || ex.loading == .stack, !isAssisted(ex) else { return [] }
        var out: [WarmupSet] = []
        for (pct, reps) in K.warmup {
            let kg = max(snapLoad(workingKg * pct, ex, profile), barFor(ex, profile))
            if kg <= (out.last?.weightKg ?? 0) + 0.05 || kg > workingKg * 0.92 { continue }
            out.append(WarmupSet(weightKg: kg, reps: reps))
        }
        return out
    }
}
