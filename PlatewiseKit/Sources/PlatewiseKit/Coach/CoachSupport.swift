import Foundation

// Small stand-ins for JavaScript behaviour the web engine relies on.

extension Array {
    /// JavaScript's sort is stable; Swift's is not promised to be.
    func stableSorted(_ less: (Element, Element) -> Bool) -> [Element] {
        enumerated().sorted { less($0.element, $1.element) || (!less($1.element, $0.element) && $0.offset < $1.offset) }.map(\.element)
    }
}
extension Sequence where Element: Hashable {
    /// First occurrences, in order (JavaScript's Set).
    func uniqued() -> [Element] { var seen = Set<Element>(); return filter { seen.insert($0).inserted } }
}
/// A dictionary that remembers insertion order (JavaScript's Map).
struct OrderedMap<Key: Hashable, Value> {
    private var index: [Key: Int] = [:]
    private(set) var entries: [(key: Key, value: Value)] = []
    subscript(key: Key) -> Value? { index[key].map { entries[$0].value } }
    mutating func set(_ key: Key, _ value: Value) {
        if let i = index[key] { entries[i].value = value } else { index[key] = entries.count; entries.append((key, value)) }
    }
}
extension OrderedMap where Value == Double {
    mutating func add(_ key: Key, _ n: Double) { set(key, (self[key] ?? 0) + n) }
}

extension Coach {
    /// A missing time and 0 both mean "not set" in the web app's data.
    static func isSet(_ t: Millis?) -> Bool { (t ?? 0) != 0 }
    static func int(_ v: Double) -> Int { v.isFinite ? Int(min(1e15, max(-1e15, v))) : 0 }
    static func roundInt(_ v: Double) -> Int { int(jsRound(v)) }
    /// A plain number as JavaScript prints it: 22 or 22.5.
    static func plain(_ v: Double) -> String { v == v.rounded() && abs(v) < 1e15 ? String(int(v)) : "\(v)" }
    static func byId(_ library: [Exercise]) -> [String: Exercise] { Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { $1 }) }

    /// JavaScript's localeCompare for ids: punctuation, then digits, then letters; lower case first on a tie.
    static func idLess(_ a: String, _ b: String) -> Bool {
        if a == b { return false }
        let x = a.unicodeScalars.map(idWeight), y = b.unicodeScalars.map(idWeight)
        for (p, q) in zip(x, y) where p.0 != q.0 { return p.0 < q.0 }
        if x.count != y.count { return x.count < y.count }
        for (p, q) in zip(x, y) where p.1 != q.1 { return p.1 < q.1 }
        return a < b
    }
    private static let punctuation: [Unicode.Scalar: UInt32] = Dictionary(uniqueKeysWithValues: " _-,;:!?.'\"()[]{}@*/\\&#%`^+<=>|~$".unicodeScalars.enumerated().map { ($0.element, UInt32($0.offset)) })
    private static func idWeight(_ s: Unicode.Scalar) -> (UInt32, UInt32) {
        if let p = punctuation[s] { return (p, 0) }
        if s.value >= 65 && s.value <= 90 { return (s.value + 32, 1) }
        return (s.value, 0)
    }

    // MARK: Text
    static func list(_ a: [String], _ word: String = "and") -> String {
        guard a.count > 1, let last = a.last else { return a.first ?? "" }
        return "\(a.dropLast().joined(separator: ", ")) \(word) \(last)"
    }
    static func lower(_ s: String) -> String { mapFirst(s) { $0.properties.lowercaseMapping } }
    static func capitalized(_ s: String) -> String { mapFirst(s) { $0.properties.uppercaseMapping } }
    private static func mapFirst(_ s: String, _ f: (Unicode.Scalar) -> String) -> String {
        guard let c = s.unicodeScalars.first, c.value <= 0xFFFF else { return s }
        return f(c) + String(s.unicodeScalars.dropFirst())
    }
    static func words(_ m: Muscle) -> String { m.label.lowercased() }
    static func words(_ l: Limitation) -> String { l.rawValue.replacingOccurrences(of: "-", with: " ") }
    /// "185 lb", "50 lb per hand", "10 lb added", "bodyweight"
    static func loadText(_ kg: Double, _ ex: Exercise, _ unit: WeightUnit) -> String {
        if isBand(ex) { return "the same band" }
        // numText cannot print absurd numbers, which a damaged import could hold.
        let text = abs(kg) < 1e12 ? weightText(kg, unit) : "\(kg) kg"
        if ex.loading == .bodyweight { return kg > 0 ? "\(text) added" : "bodyweight" }
        return text + (ex.loading == .perHand ? " per hand" : "")
    }
    /// "8, 8 and 7 reps at 185 lb"
    static func setsText(_ reps: [Int], _ kg: Double, _ ex: Exercise, _ unit: WeightUnit) -> String {
        let noun = ex.measure == .seconds ? "second" : "rep"
        let with = ex.loading == .bodyweight && kg > 0 ? "with" : "at"
        return "\(list(reps.map(String.init))) \(noun)\(reps == [1] ? "" : "s") \(isBand(ex) ? "with the band" : "\(with) \(loadText(kg, ex, unit))")"
    }
}
