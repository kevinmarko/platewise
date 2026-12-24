import Foundation

extension Coach {
    private static func kit(_ e: Equipment) -> String {
        switch e {
        case .bodyweight: "no equipment"; case .barbell: "a barbell"; case .dumbbell: "dumbbells"; case .machine: "a machine"; case .cable: "a cable"
        case .kettlebell: "a kettlebell"; case .band: "a band"; case .pullupBar: "a pull-up bar"; case .bench: "a bench"
        }
    }
    public static func substitutes(for ex: Exercise, library: [Exercise], profile: Profile) -> [Substitute] {
        if ex.isCardio { return cardioSubstitutes(for: ex, library: library, profile: profile) }
        var found: [(sub: Substitute, score: Double, length: Int)] = []
        for o in library where o.id != ex.id && !o.isCardio && o.pattern == ex.pattern && isUsable(o, profile) {
            let shared = o.primary.filter(ex.primary.contains)
            if shared.isEmpty { continue }
            let eased = ex.stresses.filter { !o.stresses.contains($0) }
            // Added in the web app's order, so ties fall the same way.
            var score = 3 * (Double(shared.count) / Double(max(o.primary.count, ex.primary.count)))
            score += o.measure == ex.measure ? 2 : 0
            score += o.loading == ex.loading ? 1 : 0
            score += o.compound == ex.compound ? 1 : 0
            score += 0.3 * Double(eased.count)
            score -= o.loading == .bodyweight && ex.loading != .bodyweight ? 1.5 : 0
            let gear = o.equipment.filter { $0 != .bodyweight && ($0 != .bench || o.equipment.count == 1) }
            let uses = gear.isEmpty ? "needs no equipment" : "uses \(list(gear.map(kit)))"
            let easier = eased.isEmpty ? "" : ", is easier on the \(list(eased.map(words))),"
            found.append((Substitute(exercise: o, why: "Also trains \(list(shared.map(words)))\(easier) and \(uses)."), score, o.name.utf16.count))
        }
        return found.stableSorted { $0.score != $1.score ? $0.score > $1.score : $0.length != $1.length ? $0.length < $1.length : idLess($0.sub.exercise.id, $1.sub.exercise.id) }.prefix(8).map(\.sub)
    }
}
