import Foundation

/// Every tunable number. [E] = supported by the ACSM 2026 resistance training position stand,
/// [P] = practitioner default: common coaching practice, not a research finding.
enum K {
    static let majorMuscles: [Muscle] = [.chest, .back, .lats, .shoulders, .quads, .hamstrings, .glutes, .core, .biceps, .triceps, .calves]
    static let minFrequency = 2            // [E] times a week per major muscle
    static let minSets = 2                 // [E] per exercise
    static let secondarySet = 0.5          // [P] credit for an assisting muscle
    static let weeklySetCap = 20.0         // [P]
    /// [P] Ceilings for generated routines.
    static func planCap(_ g: Goal) -> Double { switch g { case .strength: 14; case .muscle: 20; case .general: 12 } }
    static func experienceCap(_ e: Experience) -> Double { switch e { case .new: 12; case .novice: 16; case .intermediate, .advanced: 20 } }
    static let lightCap = 12.0             // [P] after a cautious health check
    /// Weekly ranges shown on Progress. The 10 for muscle is [E]; the rest [P].
    static func volumeTarget(_ g: Goal) -> (Double, Double) { switch g { case .strength: (6, 14); case .muscle: (10, 20); case .general: (4, 12) } }

    static let hardReps = (3, 6)           // [P]
    static let lightReps = (10, 15)        // [P]
    static let lightRir = 4                // [P]
    static let rirSlack = 1                // [P] RIR may be this far under target and still count
    /// [P] seconds between sets
    enum Rest { static let heavy = 180, heavyShort = 150, compound = 120, isolation = 75, isolationLong = 90, isolationShort = 60, supersetCompound = 90 }
    static let holdSeconds = (20, 45)      // [P]

    static let maxIncrease = 0.10          // [P]
    static let overReps = 3                // [P] extra reps before a jump bigger than 10%
    static let overSeconds = 15            // [P]
    static let secondsStep = 5             // [P]
    static let stallMisses = 2             // [P]
    static let resetMisses = 3             // [P] a third miss in a row takes weight off
    static let backOff = 0.10              // [P]
    static let layoffDays = 21             // [P]
    static let longLayoffDays = 84         // [P]
    static let longLayoffBackOff = 0.20    // [P]
    static let halfYearDays = 180          // [P]
    static let halfYearBackOff = 0.40      // [P]
    static let painBackOff = 0.50          // [P]
    static let farShortReps = 2            // [P] first set this far under the range: the weight was simply wrong
    static let farShortMaxCut = 0.40       // [P]
    static let painWindow = 56 * dayMs     // [P] how far back two painful sessions are linked
    static let painSessions = 2            // [P]

    enum Deload { static let everyWeeks = 6, sets = 0.5, load = 0.10, rir = 4, stalledLifts = 2, stallMinWeeks = 3, rirDrift = 2, fatigue = 4, fatigueTimes = 2, snoozeDays = 7.0, driftMinDays = 14.0, driftMaxDays = 35.0, driftIdealDays = 21.0 } // [P]
    static let warmup: [(Double, Int)] = [(0.4, 8), (0.6, 5), (0.8, 3)] // [P]
    static let screeningMaxAge = 365 * dayMs // [P]
    static let e1rmMaxReps = 12            // [P] rep formulas drift past here
    /// [P] time model, seconds
    enum Time { static let perRep = 4.0, maxSet = 60.0, changeover = 60.0, heavyWarmup = 240.0, supersetSwitch = 15.0 }
    /// [P] rest from which a lift counts as heavy and gets ramp-up sets
    static let heavyRest = Rest.heavyShort
    /// [P] helper credit may take a muscle this far past the direct-set cap
    static let totalCapFactor = 1.2
    /// Kettlebells as sold: every 4 kg, stamped in pounds on lb bells.
    static func bells(_ u: WeightUnit) -> [Double] { u == .kg ? [4, 8, 12, 16, 20, 24, 28, 32, 36, 40, 44, 48] : [9, 18, 26, 35, 44, 53, 62, 70, 80, 88, 97, 106] }
    static let maxExercises = 8
    static func rank(_ e: Experience) -> Int { switch e { case .new: 0; case .novice: 1; case .intermediate: 2; case .advanced: 3 } }
    static func styleRir(_ s: StyleID) -> Int { s == .basics ? 3 : 2 } // [P]
}
