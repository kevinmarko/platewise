import Foundation

public func uid() -> String { UUID().uuidString.lowercased() }
public func nowMs() -> Millis { (Date().timeIntervalSince1970 * 1000).rounded() }
public extension Millis { var date: Date { Date(timeIntervalSince1970: self / 1000) } }
public extension Date { var ms: Millis { (timeIntervalSince1970 * 1000).rounded() } }
public let dayMs: Millis = 86_400_000

/// Local Monday 00:00 of the week containing t.
public func weekStart(_ t: Millis, calendar: Calendar = .current) -> Millis {
    var c = calendar; c.firstWeekday = 2
    let start = c.startOfDay(for: t.date)
    let back = (c.component(.weekday, from: start) + 5) % 7
    // startOfDay again: where clocks skip midnight, counting back from such a day lands at 01:00.
    return c.startOfDay(for: c.date(byAdding: .day, value: -back, to: start) ?? start).ms
}
/// 75 becomes "1:15"; hours appear when needed.
public func clockText(_ seconds: Double) -> String {
    let s = max(0, Int(seconds.rounded())); let h = s / 3600, m = (s % 3600) / 60
    return (h > 0 ? "\(h):" + String(format: "%02d", m) : "\(m)") + ":" + String(format: "%02d", s % 60)
}
public func plural(_ n: Int, _ one: String, _ many: String? = nil) -> String { "\(n) \(n == 1 ? one : many ?? one + "s")" }

// MARK: Weights
public let kgPerLb = 0.45359237
/// Rounds halves up like JavaScript's Math.round, so results match the web app.
@inline(__always) func jsRound(_ v: Double) -> Double { (v + 0.5).rounded(.down) }
public func toKg(_ v: Double, _ unit: WeightUnit) -> Double { unit == .kg ? v : v * kgPerLb }
/// Display weight, cleaned to the nearest 0.05.
public func fromKg(_ kg: Double, _ unit: WeightUnit) -> Double { jsRound((unit == .kg ? kg : kg / kgPerLb) * 20) / 20 }
/// Up to two decimals, no trailing zeros.
public func numText(_ v: Double) -> String {
    guard v.isFinite, abs(v) < 1e12 else { return "0" }
    let r = jsRound(v * 100) / 100
    if r == r.rounded() { return String(Int(r)) }
    // Trimmed by hand: a regular expression here was slow on screens that format thousands of weights.
    var s = String(format: "%.2f", r)
    while s.hasSuffix("0") { s.removeLast() }
    return s
}
public func weightText(_ kg: Double, _ unit: WeightUnit) -> String { "\(numText(fromKg(kg, unit))) \(unit.rawValue)" }
public enum SnapMode: Sendable { case nearest, down, up }
/// Snaps to a multiple of `step` (display units); returns kg.
public func snapKg(_ kg: Double, _ unit: WeightUnit, step: Double, mode: SnapMode = .nearest) -> Double {
    let v = (unit == .kg ? kg : kg / kgPerLb) / step
    let n = switch mode { case .down: (v + 1e-6).rounded(.down); case .up: (v - 1e-6).rounded(.up); case .nearest: jsRound(v) }
    return toKg(n * step, unit)
}
public func plateSizes(_ unit: WeightUnit) -> [Double] { unit == .lb ? [45, 35, 25, 10, 5, 2.5, 1.25] : [25, 20, 15, 10, 5, 2.5, 1.25, 0.5] }
public func defaultBar(_ unit: WeightUnit) -> Double { unit == .lb ? 45 : 20 }
/// Plates for one side, heaviest first (display units), and what cannot be loaded in total.
/// With `owned` plates listed, only those are used.
/// `largestFirstOnly` keeps the plain largest-first fill, which is what the suggested weights are worked out with.
public func platesPerSide(totalKg: Double, barKg: Double, unit: WeightUnit, smallestKg: Double = 0, owned: [PlatePairs]? = nil, largestFirstOnly: Bool = false) -> (plates: [Double], leftover: Double) {
    if let owned, !owned.isEmpty {
        let want = (unit == .kg ? max(0, totalKg - barKg) : max(0, totalKg - barKg) / kgPerLb) / 2
        let best = sideLoads(owned, unit).last { $0.total <= want + 0.03 }
        let short = want - (best?.total ?? 0)
        return (best?.plates ?? [], short <= 0.03 ? 0 : jsRound(short * 200) / 100)
    }
    let least = fromKg(smallestKg, unit), side = fromKg(max(0, totalKg - barKg), unit) / 2
    func fill(_ side: Double, without skip: Double?) -> (plates: [Double], leftover: Double) {
        var rem = side
        var out: [Double] = []
        for p in plateSizes(unit) where p >= least - 0.01 && p != skip { while rem >= p - 0.01 { out.append(p); rem -= p } }
        return (out, jsRound(max(0, rem) * 200) / 100)
    }
    var best = fill(side, without: nil)
    guard !largestFirstOnly, best.leftover > 0, unit == .kg, least <= 0.51 else { return best }
    // 1.25 is not a multiple of 0.5, so largest first can get stuck: 64 kg on a 20 kg bar is 20 + 0.5 x 4 a side, not 20 + 1.25 + 0.5.
    // Every other plate is a multiple of 0.5, so the answer has no 1.25 or exactly one.
    let none = fill(side, without: 1.25)
    if none.leftover < best.leftover { best = none }
    if side >= 1.25 - 0.01 {
        let one = fill(side - 1.25, without: 1.25)
        if one.leftover < best.leftover { best = ((one.plates + [1.25]).sorted(by: >), one.leftover) }
    }
    return best
}
/// Step for the plus and minus buttons, in display units.
public func weightStep(_ unit: WeightUnit, _ ex: Exercise?) -> Double {
    if ex?.equipment.contains(.kettlebell) == true { return unit == .lb ? 9 : 4 }
    if ex?.loading == .perHand { return unit == .lb ? 5 : 2 }
    return unit == .lb ? 5 : 2.5
}

// MARK: Labels
public extension Muscle { var label: String { switch self {
    case .chest: "Chest"; case .back: "Upper back"; case .lats: "Lats"; case .shoulders: "Shoulders"; case .biceps: "Biceps"; case .triceps: "Triceps"; case .forearms: "Forearms"; case .quads: "Quads"
    case .hamstrings: "Hamstrings"; case .glutes: "Glutes"; case .calves: "Calves"; case .core: "Core"; case .lowerBack: "Lower back"; case .traps: "Traps"; case .adductors: "Inner thigh" } } }
public extension Equipment { var label: String { switch self {
    case .bodyweight: "Bodyweight"; case .barbell: "Barbell and rack"; case .dumbbell: "Dumbbells"; case .machine: "Machines"; case .cable: "Cables"; case .kettlebell: "Kettlebells"; case .band: "Bands"; case .pullupBar: "Pull-up bar"; case .bench: "Bench" } } }
public extension Pattern { var label: String { switch self {
    case .squat: "Squat"; case .hinge: "Hinge"; case .lunge: "Lunge"; case .hPush: "Horizontal push"; case .vPush: "Overhead push"; case .hPull: "Row"; case .vPull: "Vertical pull"; case .carry: "Carry"; case .core: "Core"; case .isolation: "Isolation" } } }
public extension Limitation { var label: String { switch self {
    case .knee: "Knees"; case .lowerBack: "Lower back"; case .shoulder: "Shoulders"; case .elbow: "Elbows"; case .wrist: "Wrists"; case .hip: "Hips"; case .neck: "Neck"; case .ankle: "Ankles" } } }

public enum Library {
    /// The built-in exercises.
    public static let builtIn: [Exercise] = {
        guard let url = Bundle.module.url(forResource: "exercises", withExtension: "json"), let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Exercise].self, from: data)) ?? []
    }()
}
