import Foundation

/// The exact weights of the current place. Everything here does nothing when none are listed.
extension Coach {
    static func usesDumbbells(_ ex: Exercise) -> Bool {
        (ex.loading == .perHand || ex.loading == .single) && ex.equipment.contains(.dumbbell) && !isKettlebell(ex)
    }
    /// The weights that can be loaded here for this exercise, in exact display units, lightest first.
    /// nil: nothing is listed, so the usual steps apply. Lifts with their own bar (EZ, trap) are left alone.
    static func ownedLoads(_ ex: Exercise, _ p: Profile) -> [Double]? {
        func shown(_ kg: Double) -> Double { p.unit == .kg ? kg : kg / kgPerLb }
        if usesDumbbells(ex) { return p.ownedDumbbellsKg.map { $0.map(shown).sorted() } }
        let bar = barFor(ex, p)
        guard bar > 0, let plates = p.ownedPlates else { return nil }
        return sideLoads(plates, p.unit).map { shown(bar) + 2 * $0.total }
    }
    /// A weight under the empty bar means a lighter bar was used, which the list says nothing about.
    static func covers(_ v: Double, _ own: [Double], _ ex: Exercise) -> Bool { ex.loading != .barbell || v >= (own.first ?? 0) - 0.06 }
    static func canBuild(_ kg: Double, _ ex: Exercise, _ p: Profile) -> Bool {
        guard let own = ownedLoads(ex, p) else { return true }
        let v = p.unit == .kg ? kg : kg / kgPerLb
        return !covers(v, own, ex) || own.contains { abs($0 - v) < 0.06 }
    }
    /// The same weight when it can be loaded here; otherwise the heaviest one below it, else the lightest there is.
    public static func fitLoad(_ kg: Double, _ ex: Exercise, _ p: Profile) -> Double {
        guard !canBuild(kg, ex, p), let own = ownedLoads(ex, p) else { return kg }
        let v = p.unit == .kg ? kg : kg / kgPerLb
        return toKg(own.last { $0 <= v } ?? own.first ?? v, p.unit)
    }
}
