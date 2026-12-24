import Foundation

/// Facts about an exercise that the tags do not carry. Names are the only signal for custom entries too.
extension Coach {
    /// An exercise name, ASCII-lowercased, searched the way the web app's regular expressions do.
    struct NameText {
        let bytes: [UInt8]
        init(_ s: String) { bytes = s.utf8.map { $0 >= 65 && $0 <= 90 ? $0 + 32 : $0 } }
        private static func isWord(_ b: UInt8) -> Bool { (b >= 97 && b <= 122) || (b >= 48 && b <= 57) || b == 95 }
        /// `start` and `end` ask for a word boundary on that side.
        func has(_ needle: String, start: Bool = false, end: Bool = false) -> Bool {
            let n = Array(needle.utf8)
            guard !n.isEmpty, bytes.count >= n.count else { return false }
            for i in 0...(bytes.count - n.count) where bytes[i] == n[0] {
                if start && i > 0 && Self.isWord(bytes[i - 1]) { continue }
                let after = i + n.count
                if end && after < bytes.count && Self.isWord(bytes[after]) { continue }
                if bytes[i..<after].elementsEqual(n) { return true }
            }
            return false
        }
        func hasAny(_ needles: [String]) -> Bool { needles.contains { has($0) } }
    }

    /// Assisted machines run backwards: more weight on the stack makes the exercise easier.
    static func isAssisted(_ ex: Exercise) -> Bool { ex.loading == .stack && NameText(ex.name).has("assisted", start: true, end: true) }
    /// Bands are tagged bodyweight: a band has no number on it, so load is never prescribed or compared.
    /// Whether an estimated 1-rep max says anything: not for holds, cardio, bodyweight or assisted work.
    public static func hasOneRepMax(_ ex: Exercise) -> Bool { ex.measure == .reps && ex.loading != .bodyweight && !ex.isCardio && !isAssisted(ex) }
    static func isBand(_ ex: Exercise) -> Bool { ex.loading == .bodyweight && ex.equipment.contains(.band) }
    static func isKettlebell(_ ex: Exercise) -> Bool { ex.loading != .bodyweight && ex.equipment.contains(.kettlebell) }
    /// EZ and trap bars (tagged barbell + machine) and landmine setups do not weigh what the straight bar weighs.
    static func usesOwnBar(_ ex: Exercise) -> Bool { ex.loading == .barbell && (ex.equipment.contains(.machine) || NameText(ex.name).hasAny(["landmine", "t-bar"])) }
    /// 0 when the lift does not use the lifter's straight bar; draw plates only when above 0.
    public static func barFor(_ ex: Exercise, _ profile: Profile) -> Double { ex.loading == .barbell && !usesOwnBar(ex) ? profile.barKg : 0 }
    /// Barbell squats, deadlifts and presses: the only lifts that go down to 3 to 6 reps.
    static func isHeavyLift(_ ex: Exercise) -> Bool {
        guard ex.compound, ex.loading == .barbell, [.squat, .hinge, .hPush, .vPush].contains(ex.pattern) else { return false }
        let n = NameText(ex.name)
        return !n.hasAny(["thrust", "bridge", "landmine", "good morning", "romanian", "push press"]) && !n.has("rdl", start: true, end: true)
    }
    static func isBallistic(_ ex: Exercise) -> Bool {
        let n = NameText(ex.name)
        return n.hasAny(["push press", "snatch", "jump", "mountain climber"]) || ["swing", "clean", "jerk", "hop"].contains { n.has($0, start: true) }
    }
    private static func loadedTrunk(_ ex: Exercise) -> Bool {
        ex.loading != .bodyweight && NameText(ex.name).hasAny(["crunch", "situp", "sit-up", "side bend", "woodchop", "rotation", "windmill"])
    }
    /// What a cautious health check allows.
    static func suitsLightStart(_ ex: Exercise) -> Bool { ex.minExperience == .new && !isBallistic(ex) && !loadedTrunk(ex) }

    /// One rule for the logger, warm-ups and the time estimate.
    public static func getsWarmup(restSec: Int, exercise ex: Exercise) -> Bool {
        restSec >= K.heavyRest && ex.compound && ex.measure == .reps && (ex.loading == .barbell || ex.loading == .stack)
    }

    static func owns(_ ex: Exercise, _ eq: [Equipment]) -> Bool { ex.equipment.allSatisfy { $0 == .bodyweight || eq.contains($0) } }
    static func isUsable(_ ex: Exercise, _ p: Profile) -> Bool {
        owns(ex, p.equipment) && !ex.stresses.contains(where: p.limitations.contains) && K.rank(ex.minExperience) <= K.rank(p.experience)
    }
    /// Set credit an exercise gives each muscle. Cardio gives none: a run is not a set of squats.
    static func credit(_ ex: Exercise) -> [(muscle: Muscle, credit: Double)] {
        ex.isCardio ? [] : (ex.primary + ex.secondary).uniqued().map { ($0, ex.primary.contains($0) ? 1 : K.secondarySet) }
    }
}
