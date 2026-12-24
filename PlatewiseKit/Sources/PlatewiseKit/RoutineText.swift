import Foundation

/// How sure the reader is about which exercise a line means.
public enum MatchConfidence: String, Sendable, Equatable { case sure, check, none }

/// One exercise line. A nil number means the text did not give it, and the exercise's usual value is used.
public struct ParsedExercise: Identifiable, Sendable, Equatable {
    /// Position in the text, counting from 0.
    public var id: Int
    /// The line as typed.
    public var line: String
    /// The words taken to be the exercise name.
    public var typed: String
    public var exerciseId: String?
    public var confidence: MatchConfidence
    /// Other likely exercises, best first.
    public var alternatives: [String]
    public var sets: Int?
    public var repLo: Int?
    public var repHi: Int?
    /// repLo and repHi are seconds.
    public var seconds: Bool
    public var rir: Int?
    public var restSec: Int?
    /// Neighbours with the same number are a superset.
    public var superset: Int?
    public var note: String?
}
public struct ParsedDay: Sendable, Equatable {
    public var name: String?
    public var exercises: [ParsedExercise]
    /// Written as "Day: name", so it is kept even when empty.
    var explicit = false
}
public struct ParsedRoutine: Sendable, Equatable {
    public var name: String?
    public var days: [ParsedDay] = []
    /// Lines that were not read as exercises or headings.
    public var ignored: [String] = []
    /// The text was too long and the end of it was not read.
    public var truncated = false
    public init() {}
    public var exercises: [ParsedExercise] { days.flatMap(\.exercises) }
}
/// The lifter's own fix for a line, keyed by the typed name.
public enum RowFix: Sendable, Equatable { case use(String), skip }

/// Reads a typed or pasted routine, and writes one out as text that reads back the same. Works offline and always gives the same answer.
public enum RoutineText {
    public static let maxCharacters = 20_000
    static let maxLines = 400, maxLineLength = 200, maxDays = 14, maxPerDay = 40

    // MARK: Reading

    /// `owned` only breaks ties between exercises that fit a name equally well.
    public static func parse(_ text: String, library: [Exercise], owned: [Equipment]? = nil) -> ParsedRoutine {
        var reader = Reader(matcher: ExerciseMatcher(library: library, owned: owned))
        let head = text.prefix(maxCharacters)
        reader.out.truncated = head.endIndex != text.endIndex
        let lines = head.split(omittingEmptySubsequences: false) { $0.isNewline }
        if lines.count > maxLines { reader.out.truncated = true }
        for raw in lines.prefix(maxLines) {
            if raw.count > maxLineLength { reader.out.truncated = true }
            reader.read(String(raw.prefix(maxLineLength)))
        }
        return reader.finish()
    }

    // MARK: Making a routine

    /// Applies the lifter's fixes. A fixed row counts as sure.
    public static func applying(_ fixes: [String: RowFix], to parsed: ParsedRoutine) -> ParsedRoutine {
        var out = parsed
        for d in out.days.indices { out.days[d].exercises = out.days[d].exercises.compactMap { applying(fixes, to: $0) } }
        return out
    }
    /// nil when the lifter skipped the line.
    public static func applying(_ fixes: [String: RowFix], to row: ParsedExercise) -> ParsedExercise? {
        var row = row
        switch fixes[row.typed] {
        case .skip: return nil
        case .use(let id): row.exerciseId = id; row.confidence = .sure
        case nil: break
        }
        return row
    }

    /// The exercise as it goes into a routine. nil when no exercise is chosen.
    public static func entry(_ row: ParsedExercise, library byId: [String: Exercise]) -> RoutineExercise? {
        guard let id = row.exerciseId, let ex = byId[id] else { return nil }
        var out = RoutineLogic.newExercise(ex)
        var notes: [String] = []
        if let n = row.sets { out.sets = n }
        if let lo = row.repLo, let hi = row.repHi {
            // A timed set cannot become reps: keep the usual reps and say what was written.
            if ex.isCardio {
                // "Treadmill 20" means minutes. Nobody writes cardio in reps.
                let k = row.seconds ? 1 : 60
                out.repLo = min(Cardio.maxSeconds, lo * k); out.repHi = min(Cardio.maxSeconds, hi * k)
            } else if row.seconds && ex.measure == .reps { notes.append("\(lo == hi ? "\(lo)" : "\(lo) to \(hi)") s each set") }
            else { out.repLo = min(3600, lo); out.repHi = min(3600, hi) }
        }
        if let r = row.rir, !ex.isCardio { out.rir = r }
        if let r = row.restSec { out.restSec = r }
        if let n = row.note { notes.insert(n, at: 0) }
        out.note = notes.isEmpty ? nil : notes.joined(separator: ". ")
        return out
    }

    /// nil when not one line has an exercise. Lines without one are left out.
    public static func makeRoutine(_ parsed: ParsedRoutine, library: [Exercise], goal: Goal, takenNames: Set<String> = []) -> Routine? {
        let byId = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var days: [(name: String?, list: [RoutineExercise])] = []
        for day in parsed.days {
            var groups: [Int: String] = [:]
            let list = day.exercises.compactMap { row -> RoutineExercise? in
                guard var e = entry(row, library: byId) else { return nil }
                if let g = row.superset { let tag = groups[g] ?? uid(); groups[g] = tag; e.supersetGroup = tag }
                return e
            }
            var tidy = list
            RoutineLogic.tidySupersets(&tidy)
            if !tidy.isEmpty || day.explicit { days.append((day.name, tidy)) }
        }
        guard days.contains(where: { !$0.list.isEmpty }) else { return nil }
        var name = parsed.name ?? (days.count == 1 ? days[0].name : nil) ?? "My routine"
        if parsed.name == nil {
            let base = name; var i = 2
            while takenNames.contains(name) { name = "\(base) \(i)"; i += 1 }
        }
        let built = days.enumerated().map { i, d in
            RoutineDay(name: d.name ?? (days.count == 1 ? name : "Workout \(i + 1)"), exercises: d.list)
        }
        return Routine(name: name, goal: goal, days: built)
    }

    // MARK: Writing

    /// Readable text to send to a friend. `parse` reads it back exactly.
    public static func share(_ r: Routine, library: [Exercise]) -> String {
        let byId = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var out = ["Routine: \(oneLine(r.name))"]
        for day in r.days {
            out.append("")
            out.append("Day: \(oneLine(day.name))")
            var list = day.exercises
            RoutineLogic.tidySupersets(&list)
            var letter = -1, place = 0, group: String?
            for (i, e) in list.enumerated() {
                let ex = byId[e.exerciseId]
                let label: String
                if let g = e.supersetGroup {
                    if g != group { letter += 1; place = 0 }
                    place += 1
                    label = "\(Character(UnicodeScalar(UInt8(65 + letter % 26))))\(place)"
                } else {
                    label = "\(i + 1)"
                }
                group = e.supersetGroup
                let reps = e.repLo == e.repHi ? "\(e.repLo)" : "\(e.repLo)-\(e.repHi)"
                var line = "\(label). \(oneLine(ex?.name ?? "Removed exercise")): \(e.sets) x \(reps)\(ex?.measure == .seconds ? " s" : ""), RIR \(e.rir), rest \(e.restSec) s"
                if let ex, ex.isCardio { line = "\(label). \(oneLine(ex.name)): \(e.sets) x \(cardioAmount(e)), rest \(e.restSec) s" }
                if let n = e.note, !n.isEmpty { line += ", note: \(oneLine(n))" }
                out.append(line)
            }
        }
        return out.joined(separator: "\n") + "\n"
    }
    /// "20 min", "20-30 min" or "90 s". No reps in reserve: that is about lifting.
    private static func cardioAmount(_ e: RoutineExercise) -> String {
        let minutes = e.repLo % 60 == 0 && e.repHi % 60 == 0, k = minutes ? 60 : 1
        return (e.repLo == e.repHi ? "\(e.repLo / k)" : "\(e.repLo / k)-\(e.repHi / k)") + (minutes ? " min" : " s")
    }
    private static func oneLine(_ s: String) -> String { s.split { $0.isNewline }.joined(separator: " ") }
}

// MARK: - Line reader

private struct Rx {
    let re: NSRegularExpression
    init(_ pattern: String) { re = try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) }
    /// The first match: the whole text and each group ("" when a group did not take part).
    func first(_ s: String) -> (range: Range<String.Index>, g: [String])? {
        guard let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), let r = Range(m.range, in: s) else { return nil }
        return (r, (0..<m.numberOfRanges).map { i in Range(m.range(at: i), in: s).map { String(s[$0]) } ?? "" })
    }
    func test(_ s: String) -> Bool { first(s) != nil }
    func replace(_ s: String, with t: String) -> String { re.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: t) }
}

private enum P {
    static let shared = Rx(#"^\s*([0-9]{1,3}|[A-Z][0-9]{1,2})\. (.+): ([0-9]{1,3}) x ([0-9]{1,4})(?:-([0-9]{1,4}))?( s)?, RIR ([0-9]{1,2}), rest ([0-9]{1,4}) s(?:, note: (.*))?$"#)
    /// The same line for cardio.
    static let sharedCardio = Rx(#"^\s*([0-9]{1,3}|[A-Z][0-9]{1,2})\. (.+): ([0-9]{1,3}) x ([0-9]{1,5})(?:-([0-9]{1,5}))? (min|s), rest ([0-9]{1,4}) s(?:, note: (.*))?$"#)
    static let bullet = Rx(#"^\s*(?:(?:[-*•·▪◦‣>]+|\[[ x]?\]|#{1,6}|\(?[0-9]{1,2}\)|[0-9]{1,2}\.(?![0-9])|[a-z]\))\s*)+"#)
    static let label = Rx(#"^\s*(?:([a-f])([1-9])|([1-9])([a-f]))(?:[.):]|\s-)\s*|^\s*([A-F])([1-9])\s+(?=[A-Za-z])"#)
    static let supersetHead = Rx(#"^\s*(?:super[ -]?sets?|giant sets?|tri[ -]?sets?|circuit|ss)\b\s*[a-z0-9]?\s*(?:[:\-]|$)\s*"#)
    static let supersetWith = Rx(#"^\s*(?:super[ -]?set(?:ted)? with|ss with)\b\s*:?\s*"#)
    static let note = Rx(#"(?:^|[,;(])\s*notes?\s*:\s*(.*)$"#)
    static let routineName = Rx(#"^\s*(?:routine|program(?:me)?|plan)\s*(?:name)?\s*:\s*(.+)$"#)
    static let dayName = Rx(#"^\s*day:\s+(.+)$"#)
    static let segments = Rx(#"\s+/\s+|\s*[;|•]\s*"#)
    static let carry = Rx(#"(?<![0-9.])([0-9]{1,2})\s*x\s*([0-9]{1,4})\s*m\b"#)
    static let aside = Rx(#"^\s*(?:warm[ -]?up|cool[ -]?down|cardio|notes?|tips?)\s*[:\-]"#)
    static let cardioHead = Rx(#"^\s*cardio\s*[:\-]\s*(?=\S)"#)
    static let finisher = Rx(#"^\s*finisher\s*[:\-]\s*"#)
    static let leadingCount = Rx(#"^\s*([0-9]{1,3})\s+(?=[A-Za-z])(?!degree|sets?\b|reps?\b|x\b|s\b|sec|min|m\b)"#)
    static let pieces = Rx(#",|\s+\+\s*|\s+&\s+(?=[a-z])|\bsuper[ -]?set(?:ted)? with\b|\bfollowed by\b|\bthen\b"#)

    // Numbers, tried in this order. Each match is cut out of the line.
    static let tempo = Rx(#"\btempo\s*:?\s*([0-9x](?:[-/]?[0-9x]){2,3})\b"#)
    static let rest = Rx(#"(?:\brest(?:ing)?|\br)\s*(?:time|period)?\s*[:=]?\s*([0-9]{1,2}):([0-5][0-9])\b|(?:\brest(?:ing)?\b|\br(?=[0-9]))\s*(?:time|period)?\s*[:=]?\s*(?:[0-9]{1,3}\s*(?:-|to)\s*)?([0-9]{1,4}(?:\.[0-9])?)(?![0-9]|\.[0-9]|\s*x)\s*(minutes?|mins?|m\b|seconds?|secs?|s\b|['"])?"#)
    static let restAfter = Rx(#"\b(?:([0-9]{1,2}):([0-5][0-9])|([0-9]{1,4}(?:\.[0-9])?)\s*-?\s*(minutes?|mins?|m|seconds?|secs?|s)?)\s*(?:of\s+)?rest\b"#)
    static let rir = Rx(#"(?:@\s*)?(?:\brir\s*[:=]?\s*([0-9]{1,2})(?:\s*-\s*[0-9])?|\b([0-9])(?:\s*-\s*[0-9])?\s*(?:rir\b|reps? in reserve|in the tank))"#)
    static let rpe = Rx(#"(?:@\s*)?\brpe\s*[:=]?\s*([0-9]{1,2}(?:\.5)?)(?:\s*-\s*[0-9]{1,2})?"#)
    static let failure = Rx(#"\b(?:to|until)\s+(?:technical\s+)?failure\b"#)
    static let side = Rx(#"\b(?:each|per)\s+(?:side|leg|arm|hand)\b|/\s*(?:side|leg|arm)\b|\be/s\b|\bea\.?(?:\s+(?:side|leg|arm))?(?![a-z])"#)
    static let percent = Rx(#"(?:@\s*)?\b[0-9]{1,3}(?:\.[0-9])?\s*%(?:\s*(?:of\s+)?1\s*rm)?"#)
    static let weight = Rx(#"(?:@\s*|\+\s*|\bwith\s+|\bat\s+)?(?:\b[0-9]{1,2}\s*x\s*)?\b[0-9]{1,4}(?:\.[0-9]{1,2})?\s*(?:lbs?|pounds?|kgs?|kilos?|#)(?![a-z])(?:\s*(?:dbs?|dumbbells?)\b)?"#)
    static let distance = Rx(#"\b(?:[0-9]{1,5}(?:[.,][0-9]{1,2})?\s*-?\s*(?:meters?|metres?|yards?|yds?|feet|ft|miles?|mi|km|k|steps)|[0-9]{3,5}\s*m)\b"#)
    static let bodyweight = Rx(#"@\s*(?:bw|body ?weight)\b"#)
    static let triple = Rx(#"(?<![0-9.])([0-9]{1,4}(?:\.[0-9])?)\s*x\s*([0-9]{1,3})\s*x\s*([0-9]{1,4}(?:\.[0-9])?)(?![0-9.])"#)
    static let setsOf = Rx(#"(?<![0-9.])([0-9]{1,2})(?:\s*-\s*[0-9]{1,2})?\s*(?:(?:working|work|hard)\s+)?sets?\s*(?:(?:of|x|×|@|:)\s*)?(?:([0-9]{1,4})(?:\s*(?:-|to)\s*([0-9]{1,4}))?|(amrap|max|failure))?\s*(seconds?|secs?\b|s\b|minutes?|mins?\b)?(?:\s*reps?\b)?"#)
    static let cross = Rx(#"(?<![0-9.])([0-9]{1,4}(?:\.[0-9])?)\s*x\s*(?:([0-9]{1,4})(?![0-9]*\.[0-9])(?:\s*(?:-|to)\s*([0-9]{1,4}))?|(amrap\b|max\b|f\b|failure\b))\s*(\+)?\s*(seconds?\b|secs?\b|s\b|minutes?\b|mins?\b|reps?\b)?"#)
    static let list = Rx(#"(?<![0-9.])[0-9]{1,2}\+?(?:\s*[-/,]\s*[0-9]{1,2}\+?){2,11}(?![0-9])(?:\s*reps?\b)?"#)
    static let setsOnly = Rx(#"\bsets?\s*[:=]\s*([0-9]{1,2})|(?<![0-9.])([0-9]{1,2})\s*(?:(?:working|work|hard)\s+)?sets?\b"#)
    static let repsOnly = Rx(#"\breps?\s*[:=]\s*([0-9]{1,3})(?:\s*(?:-|to)\s*([0-9]{1,3}))?|(?<![0-9.])([0-9]{1,3})(?:\s*(?:-|to)\s*([0-9]{1,3}))?\s*reps?\b|(?<![a-z0-9])x\s*([0-9]{1,3})(?:\s*-\s*([0-9]{1,3}))?(?![a-z0-9])"#)
    static let amrap = Rx(#"\bamrap\b|\bmax(?:imum)?\s+reps?\b"#)
    static let time = Rx(#"(?<![0-9.])([0-9]{1,4})(?:\s*(?:-|to)\s*([0-9]{1,4}))?\s*-?\s*(seconds?|secs?|s|minutes?|mins?)\b(?:\s*(?:hold|each)\b)?"#)
    /// "25:00", minutes and seconds.
    static let clock = Rx(#"(?<![0-9:.])(?:([0-9]):)?([0-9]{1,3}):([0-5][0-9])(?![0-9:])"#)
    static let bareRange = Rx(#"(?<![0-9.])([0-9]{1,2})\s*(?:-|to)\s*([0-9]{1,2})(?![0-9])\s*$"#)

    static let parens = Rx(#"\(([^()]*)\)"#)
    static let headingWords: Set<String> = Set("day workout session push pull legs leg upper lower full body chest back arms arm shoulders shoulder biceps triceps glutes quads hamstrings core abs monday tuesday wednesday thursday friday saturday sunday mon tue tues wed thu thur thurs fri sat sun heavy light volume hypertrophy strength power pump week phase block and a b c d e f 1 2 3 4 5 6 7 one two three four five my the of".split(separator: " ").map(String.init))
    static let dayWords: Set<String> = Set("day workout session monday tuesday wednesday thursday friday saturday sunday".split(separator: " ").map(String.init))
    static let filler: Set<String> = Set("x of reps rep sets set do perform and for at on with each the a an hold holds".split(separator: " ").map(String.init))
}

private struct Numbers {
    var sets: Int?, repLo: Int?, repHi: Int?, rir: Int?, restSec: Int?, seconds = false
    var notes: [String] = []
    var found: Bool { sets != nil || repLo != nil || rir != nil || restSec != nil || !notes.isEmpty }
}

private struct Reader {
    var matcher: ExerciseMatcher
    var out = ParsedRoutine()
    private var count = 0
    private var groups = 0
    /// An open "Superset:" block, closed by a blank line or a heading.
    private var block: Int?
    /// The letter of the last A1-style label.
    private var letter: (String, Int)?

    init(matcher: ExerciseMatcher) { self.matcher = matcher }

    mutating func finish() -> ParsedRoutine {
        out.days.removeAll { $0.exercises.isEmpty && !$0.explicit }
        // A superset of one is not a superset.
        for d in out.days.indices {
            var size: [Int: Int] = [:]
            for e in out.days[d].exercises { if let g = e.superset { size[g, default: 0] += 1 } }
            for i in out.days[d].exercises.indices where size[out.days[d].exercises[i].superset ?? -1] == 1 { out.days[d].exercises[i].superset = nil }
        }
        return out
    }

    private mutating func open(_ name: String?, explicit: Bool = false) {
        block = nil; letter = nil
        // A heading with nothing under it, before any exercise, names the routine.
        if !explicit, let last = out.days.last, last.exercises.isEmpty, !last.explicit {
            if out.name == nil && out.days.count == 1 { out.name = last.name }
            out.days.removeLast()
        }
        if out.days.count < RoutineText.maxDays { out.days.append(ParsedDay(name: name, exercises: [], explicit: explicit)) }
    }

    private static func clean(_ s: String) -> String {
        var t = s
        for (a, b) in [("×", "x"), ("✕", "x"), ("✖", "x"), ("–", "-"), ("—", "-"), ("−", "-"), ("’", "'"), ("“", "\""), ("”", "\""), ("\t", " "), ("**", " "), ("__", " "), ("\u{00A0}", " "), ("\r", " "), ("\u{FEFF}", "")] {
            t = t.replacingOccurrences(of: a, with: b)
        }
        return t.trimmingCharacters(in: .whitespaces)
    }

    mutating func read(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { block = nil; letter = nil; return }
        if let m = P.shared.first(trimmed) { shared(trimmed, m.g); return }
        if let m = P.sharedCardio.first(trimmed) {
            func seconds(_ s: String) -> String { Int(s).map { "\($0 * (m.g[6] == "min" ? 60 : 1))" } ?? "" }
            shared(trimmed, Array(m.g[0...3]) + [seconds(m.g[4]), seconds(m.g[5]), " s", ""] + m.g[7...8], top: Cardio.maxSeconds)
            return
        }
        var line = Self.clean(raw)
        // "Push day / Bench 3x5 / Plank" is several lines written as one.
        let parts = split(line)
        if parts.count > 1 { parts.forEach { read($0) }; return }
        if let m = P.routineName.first(line) { out.name = String(m.g[1].prefix(80)); return }
        if let m = P.dayName.first(line) { open(String(m.g[1].prefix(80)), explicit: true); return }
        let hashed = line.hasPrefix("#")
        line = P.bullet.replace(line, with: "")
        if line.isEmpty { return }
        // A lone star marks emphasis; between numbers it means "times".
        line = line.replacingOccurrences(of: "(?<=[0-9]) ?\\* ?(?=[0-9])", with: "x", options: .regularExpression).replacingOccurrences(of: "*", with: "")

        // "Cardio: 20 min treadmill" names an exercise; "Cardio: something easy" does not.
        if let m = P.cardioHead.first(line) {
            let tail = String(line[m.range.upperBound...]), found = matcher.match(extract(tail).0)
            if let id = found.id, found.confidence != .none, matcher.cardio.contains(id) { items(tail, group: nil, raw: raw); return }
        }
        // Warm-ups, other cardio and tips are not exercises in the routine.
        if P.aside.test(line) { ignore(raw); return }
        line = P.finisher.replace(line, with: "")
        if let m = P.supersetHead.first(line) {
            letter = nil
            let tail = String(line[m.range.upperBound...])
            if tail.trimmingCharacters(in: .whitespaces).isEmpty { groups += 1; block = groups }
            else { block = nil; groups += 1; items(tail, group: groups, raw: raw) }
            return
        }
        if hashed || isHeading(line) {
            let name = line.trimmingCharacters(in: CharacterSet(charactersIn: " :-=_#"))
            if !name.isEmpty { open(String(name.prefix(80))) }
            return
        }
        // "Push day: bench 3x5" or "Day 2 - squat 5x5".
        for separator in [":", " - "] {
            if let r = line.range(of: separator) {
                let head = String(line[..<r.lowerBound]), tail = String(line[r.upperBound...])
                if isHeading(head) && !tail.trimmingCharacters(in: .whitespaces).isEmpty {
                    open(String(head.trimmingCharacters(in: .whitespaces).prefix(80)))
                    items(tail, group: nil, raw: raw)
                    return
                }
            }
        }
        if let m = P.supersetWith.first(line) {
            let tail = String(line[m.range.upperBound...])
            if let d = out.days.indices.last, let i = out.days[d].exercises.indices.last {
                if out.days[d].exercises[i].superset == nil { groups += 1; out.days[d].exercises[i].superset = groups }
                items(tail, group: out.days[d].exercises[i].superset, raw: raw)
            } else { items(tail, group: nil, raw: raw) }
            return
        }
        items(line, group: block, raw: raw)
    }

    private mutating func isHeading(_ line: String) -> Bool {
        let text = P.parens.replace(line, with: " ").trimmingCharacters(in: CharacterSet(charactersIn: " -=_"))
        let colon = text.hasSuffix(":")
        let words = text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        guard !words.isEmpty, words.count <= 7 else { return false }
        if words == ["rest", "day"] { return false }
        let plain = text.trimmingCharacters(in: CharacterSet(charactersIn: ":"))
        if matcher.match(plain).confidence == .sure { return false }
        if words.allSatisfy({ P.headingWords.contains($0) || Int($0) != nil }) && words.contains(where: { Int($0) == nil }) && !(words.count == 1 && words[0].count == 1) {
            return true
        }
        let hasScheme = P.cross.test(text) || P.setsOf.test(text) || P.repsOnly.test(text) || P.list.test(text)
        if hasScheme { return false }
        if ["split", "routine", "program", "programme"].contains(words[words.count - 1]) && words.count <= 5 { return true }
        if ["day", "workout", "session"].contains(words[0]) && words.count <= 6 { return true }
        if words.count <= 6 && words.contains(where: { P.dayWords.contains($0) }) { return true }
        return colon && words.count <= 5 && matcher.match(plain).confidence == .none && !["note", "notes", "warm", "warmup", "tip", "tips"].contains(words[0])
    }

    /// Cuts at " / ", ";" and "|", keeping pieces that are only numbers or words about the one before.
    private mutating func split(_ line: String) -> [String] {
        if P.note.test(line) { return [line] }
        var out: [String] = []
        var rest = line, joint = ""
        func add(_ part: String) {
            let part = part.trimmingCharacters(in: .whitespaces)
            if part.isEmpty { return }
            if out.isEmpty || P.supersetHead.test(part) || isHeading(part) || startsExercise(part) { out.append(part) } else { out[out.count - 1] += joint + part }
        }
        while let m = P.segments.first(rest) {
            add(String(rest[..<m.range.lowerBound]))
            joint = m.g[0]
            rest = String(rest[m.range.upperBound...])
        }
        add(rest)
        return out
    }

    /// Splits a line into exercises. A piece with numbers only belongs to the exercise before it.
    private mutating func items(_ line: String, group: Int?, raw: String) {
        var text = line
        var trailing: String?
        if let m = P.note.first(text) {
            trailing = m.g[1].trimmingCharacters(in: .whitespaces)
            text = String(text[..<m.range.lowerBound])
        }
        var pieces: [String] = []
        var joint = ""
        var rest = Substring(text)
        func add(_ piece: String) {
            let piece = piece.trimmingCharacters(in: .whitespaces)
            if piece.isEmpty { return }
            if pieces.isEmpty || startsExercise(piece) { pieces.append(piece) } else { pieces[pieces.count - 1] += joint + piece }
        }
        var joins: [Bool] = []
        while let m = P.pieces.first(String(rest)), !m.g[0].isEmpty {
            let s = String(rest)
            let before = pieces.count
            add(String(s[..<m.range.lowerBound]))
            if pieces.count > before && before > 0 { joins.append(joint.contains("+") || joint.contains("&") || joint.lowercased().contains("set")) }
            joint = m.g[0]
            rest = Substring(s[m.range.upperBound...])
        }
        let before = pieces.count
        add(String(rest))
        if pieces.count > before && before > 0 { joins.append(joint.contains("+") || joint.contains("&") || joint.lowercased().contains("set")) }

        var chain: Int?
        for (i, piece) in pieces.enumerated() {
            var g = group
            // "a + b" is a superset, and so is "a superset with b".
            if g == nil {
                if i < joins.count && joins[i] { if chain == nil { groups += 1; chain = groups }; g = chain }
                else if i > 0 && i - 1 < joins.count && joins[i - 1] { g = chain }
                else { chain = nil }
            }
            one(piece, group: g, note: i == pieces.count - 1 ? trailing : nil, raw: pieces.count == 1 ? raw : piece)
        }
        if pieces.isEmpty, let t = trailing, !t.isEmpty { ignore(raw) }
    }

    private mutating func startsExercise(_ piece: String) -> Bool {
        var p = piece
        if let m = P.label.first(p) { p = String(p[m.range.upperBound...]) }
        let (name, _, _) = extract(P.bullet.replace(p, with: ""))
        if name.isEmpty { return false }
        if matcher.match(name).confidence != .none { return true }
        // Unknown words count as a new exercise only when they come with their own sets or reps.
        return P.cross.test(piece) || P.setsOf.test(piece)
    }

    private mutating func ignore(_ raw: String) {
        if out.ignored.count < 50 { out.ignored.append(raw.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    private mutating func shared(_ line: String, _ g: [String], top: Int = 3600) {
        let typed = g[2]
        let found = matcher.match(typed)
        var group: Int?
        if let first = g[1].first, first.isLetter {
            let key = String(first)
            if letter?.0 != key || g[1].dropFirst() == "1" { groups += 1; letter = (key, groups) }
            group = letter?.1
        } else { letter = nil }
        let lo = bound(Int(g[4]), 1, top), hi = bound(Int(g[5]) ?? Int(g[4]), 1, top)
        append(ParsedExercise(id: count, line: line, typed: typed, exerciseId: found.id, confidence: found.confidence, alternatives: found.alternatives,
                              sets: bound(Int(g[3]), 1, 20), repLo: lo, repHi: hi, seconds: !g[6].isEmpty, rir: bound(Int(g[7]), 0, 10), restSec: bound(Int(g[8]), 0, 900),
                              superset: group, note: g[9].isEmpty ? nil : g[9]))
    }

    private func bound(_ v: Int?, _ lo: Int, _ hi: Int) -> Int? { v.map { min(hi, max(lo, $0)) } }

    private mutating func append(_ row: ParsedExercise) {
        if out.days.isEmpty { out.days.append(ParsedDay(name: nil, exercises: [])) }
        guard out.days[out.days.count - 1].exercises.count < RoutineText.maxPerDay else { out.truncated = true; return }
        out.days[out.days.count - 1].exercises.append(row)
        count += 1
    }

    private mutating func one(_ piece: String, group: Int?, note: String?, raw: String) {
        var text = piece
        var group = group
        if let m = P.label.first(text) {
            let key = (m.g[1] + m.g[4] + m.g[5]).uppercased(), place = m.g[2] + m.g[3] + m.g[6]
            if letter?.0 != key || place == "1" { groups += 1; letter = (key, groups) }
            group = letter?.1
            text = String(text[m.range.upperBound...])
        } else if block == nil { letter = nil }
        text = P.bullet.replace(text, with: "")
        let (name, numbers, extra) = extract(text)
        var notes = numbers.notes
        if !extra.isEmpty { notes.append(extra) }
        if let note, !note.isEmpty { notes.append(note) }
        let found = matcher.match(name)
        let wordCount = name.split(separator: " ").count
        if name.isEmpty || (found.confidence == .none && (wordCount > 6 || (!numbers.found && (wordCount > 4 || name.hasSuffix(".") || !found.looksLikeExercise)))) {
            ignore(raw)
            return
        }
        append(ParsedExercise(id: count, line: raw.trimmingCharacters(in: .whitespacesAndNewlines), typed: name, exerciseId: found.id, confidence: found.confidence,
                              alternatives: found.alternatives, sets: numbers.sets, repLo: numbers.repLo, repHi: numbers.repHi, seconds: numbers.seconds,
                              rir: numbers.rir, restSec: numbers.restSec, superset: group, note: notes.isEmpty ? nil : String(notes.joined(separator: ". ").prefix(200))))
    }

    /// The exercise name, the numbers, and any words left over.
    private func extract(_ input: String) -> (String, Numbers, String) {
        var s = input
        var n = Numbers()
        let cut = " \u{1} "
        func take(_ rx: Rx, _ use: (_ g: [String], _ whole: String) -> Bool) {
            guard let m = rx.first(s), use(m.g, m.g[0]) else { return }
            s.replaceSubrange(m.range, with: cut)
        }
        func num(_ t: String) -> Int? { Int(t) ?? Double(t).map { Int($0.rounded()) } }
        func setSets(_ v: Int?) { if n.sets == nil, let v { n.sets = bound(v, 1, 20) } }
        func setReps(_ lo: Int?, _ hi: Int?, unit: String = "") {
            guard n.repLo == nil, let a = lo else { return }
            let u = unit.lowercased()
            let timed = u.hasPrefix("s") || u.hasPrefix("m")
            let k = u.hasPrefix("m") ? 60 : 1
            let b = hi ?? a
            n.repLo = bound(min(a, b) * k, 1, timed ? Cardio.maxSeconds : 200)
            n.repHi = bound(max(a, b) * k, 1, timed ? Cardio.maxSeconds : 200)
            n.seconds = timed
        }
        func seconds(_ value: String, _ unit: String) -> Int? {
            guard let v = Double(value) else { return nil }
            let u = unit.lowercased()
            let minutes = u.hasPrefix("m") || u == "'" || (u.isEmpty && v <= 10)
            return bound(Int((minutes ? v * 60 : v).rounded()), 0, 900)
        }
        var aside: [String] = []
        while let m = P.parens.first(s) {
            let inside = m.g[1].trimmingCharacters(in: .whitespaces)
            // Numbers in brackets are read with the line; words are a note.
            if inside.rangeOfCharacter(from: .decimalDigits) != nil || P.side.test(inside) || P.amrap.test(inside) {
                s.replaceSubrange(m.range, with: " \u{1} " + inside + " \u{1} ")
            } else {
                if !inside.isEmpty { aside.append(inside) }
                s.replaceSubrange(m.range, with: " ")
            }
        }
        take(P.tempo) { g, _ in n.notes.append("Tempo \(g[1])"); return true }
        let restFrom: ([String]) -> Bool = { g in
            if let m = Int(g[1]), let sec = Int(g[2]) { n.restSec = bound(m * 60 + sec, 0, 900) } else { n.restSec = seconds(g[3], g[4]) }
            return n.restSec != nil
        }
        take(P.rest) { g, _ in restFrom(g) }
        if n.restSec == nil { take(P.restAfter) { g, _ in restFrom(g) } }
        take(P.rir) { g, _ in n.rir = bound(Int(g[1] + g[2]), 0, 10); return true }
        take(P.rpe) { g, _ in if n.rir == nil { n.rir = bound(num(g[1]).map { 10 - $0 }, 0, 10) }; return true }
        take(P.failure) { _, _ in n.rir = 0; return true }
        take(P.side) { _, _ in n.notes.append("Each side"); return true }
        take(P.percent) { _, w in n.notes.append(w.trimmingCharacters(in: CharacterSet(charactersIn: "@ "))); return true }
        for _ in 0..<2 {
            take(P.weight) { _, w in
                var t = w.trimmingCharacters(in: CharacterSet(charactersIn: "@+ "))
                for lead in ["with ", "at "] where t.lowercased().hasPrefix(lead) { t = String(t.dropFirst(lead.count)) }
                n.notes.append(w.contains("+") ? "Add \(t)" : t)
                return true
            }
        }
        take(P.carry) { g, _ in setSets(Int(g[1])); n.notes.append("\(g[2]) m each set"); return true }
        take(P.distance) { _, w in n.notes.append(w); return true }
        take(P.bodyweight) { _, _ in true }
        take(P.triple) { g, _ in
            guard let a = num(g[1]), let b = num(g[2]), let c = num(g[3]) else { return false }
            // 3x8x135 is sets, reps, weight. 225x5x3 is weight, reps, sets.
            if a > 20 { setSets(c); setReps(b, nil); n.notes.append("Weight \(g[1])") } else { setSets(a); setReps(b, nil); n.notes.append("Weight \(g[3])") }
            return true
        }
        take(P.setsOf) { g, _ in
            setSets(Int(g[1]))
            if !g[4].isEmpty { n.notes.append("As many reps as you can"); n.rir = n.rir ?? 0 }
            else { setReps(Int(g[2]), Int(g[3]), unit: g[5]) }
            return true
        }
        take(P.cross) { g, _ in
            guard let a = num(g[1]) else { return false }
            let unit = g[6].lowercased().hasPrefix("r") ? "" : g[6]
            if a > 20 { n.notes.append("Weight \(g[1])") } else { setSets(a) }
            if !g[4].isEmpty { n.notes.append("As many reps as you can"); n.rir = n.rir ?? 0 }
            else { setReps(Int(g[2]), Int(g[3]), unit: unit); if !g[5].isEmpty { n.notes.append("More reps if you can") } }
            return true
        }
        take(P.list) { _, w in
            let values = w.split { !$0.isNumber }.compactMap { Int($0) }.filter { $0 > 0 }
            guard let lo = values.min(), let hi = values.max() else { return false }
            let text = w.replacingOccurrences(of: "reps", with: "").replacingOccurrences(of: " ", with: "")
            setSets(values.count)
            setReps(lo, hi)
            if lo != hi { n.notes.append("Reps \(text)") }
            return true
        }
        take(P.setsOnly) { g, _ in setSets(Int(g[1] + g[2])); return true }
        take(P.repsOnly) { g, _ in setReps(Int(g[1] + g[3] + g[5]), Int(g[2] + g[4] + g[6])); return true }
        take(P.amrap) { _, _ in n.notes.append("As many reps as you can"); n.rir = n.rir ?? 0; return true }
        take(P.time) { g, _ in
            if n.repLo != nil { return false }
            setReps(Int(g[1]), Int(g[2]), unit: g[3])
            return true
        }
        if n.repLo == nil {
            take(P.clock) { g, _ in
                let s = (Int(g[1]) ?? 0) * 3600 + (Int(g[2]) ?? 0) * 60 + (Int(g[3]) ?? 0)
                guard s > 0 else { return false }
                n.repLo = bound(s, 1, Cardio.maxSeconds); n.repHi = n.repLo; n.seconds = true
                return true
            }
        }
        if n.repLo == nil && n.sets == nil { take(P.leadingCount) { g, _ in setReps(Int(g[1]), nil); return true } }
        if n.repLo == nil { take(P.bareRange) { g, _ in setReps(Int(g[1]), Int(g[2])); return true } }

        var name = ""
        var extra = aside
        for chunk in s.split(separator: "\u{1}") {
            var words = chunk.split(separator: " ").map(String.init)
            let junk = CharacterSet(charactersIn: " -:,;.@+=/|\"'!?~_[]{}<>")
            words = words.map { $0.trimmingCharacters(in: junk) }.filter { !$0.isEmpty }
            while let f = words.first, P.filler.contains(f.lowercased()) { words.removeFirst() }
            while let l = words.last, P.filler.contains(l.lowercased()) { words.removeLast() }
            let text = words.joined(separator: " ")
            if text.rangeOfCharacter(from: .letters) == nil { continue }
            if name.isEmpty {
                // "Bench press - pause at the chest": words after a dash are a note.
                if let r = chunk.range(of: " - ") {
                    let head = String(chunk[..<r.lowerBound]).trimmingCharacters(in: junk), tail = String(chunk[r.upperBound...]).trimmingCharacters(in: junk)
                    if !head.isEmpty && !tail.isEmpty { name = head; extra.append(tail); continue }
                }
                name = text
            } else {
                extra.append(text)
            }
        }
        return (String(name.prefix(80)), n, extra.joined(separator: ". "))
    }
}

// MARK: - Matching names

struct ExerciseMatch: Equatable {
    var id: String?
    var confidence: MatchConfidence
    var alternatives: [String]
    /// Shares a word with something in the library.
    var looksLikeExercise: Bool
}

struct ExerciseMatcher {
    private struct Name { let words: [String]; let key: String; let set: Set<String> }
    private struct Item { let id: String; let names: [Name]; let rank: Int; let owned: Bool; let equipment: Set<String> }
    private let items: [Item]
    private let vocabulary: Set<String>
    /// Ids of the cardio exercises.
    let cardio: Set<String>
    private var cache: [String: ExerciseMatch] = [:]

    private static let abbreviations: [String: String] = [
        "db": "dumbbell", "dbs": "dumbbell", "bb": "barbell", "kb": "kettlebell", "kbs": "kettlebell", "bw": "bodyweight",
        "ohp": "overhead press", "rdl": "romanian deadlift", "rdls": "romanian deadlift", "bss": "bulgarian split squat", "cgbp": "close grip bench press",
        "bp": "bench press", "dl": "deadlift", "oh": "overhead", "inc": "incline", "ext": "extension", "exts": "extension", "tri": "triceps", "tricep": "triceps", "tris": "triceps",
        "bicep": "biceps", "bis": "biceps", "pushup": "push up", "pushups": "push up", "pullup": "pull up", "pullups": "pull up", "chinup": "chin up", "chinups": "chin up",
        "pressup": "push up", "pushdowns": "pushdown", "pressdown": "pushdown", "pressdowns": "pushdown", "pulldowns": "pulldown", "skullcrusher": "skull crusher", "skullcrushers": "skull crusher",
        "flye": "fly", "flyes": "fly", "flys": "fly", "flies": "fly", "delts": "delt", "lats": "lat", "calves": "calf", "ups": "up", "facepull": "face pull", "facepulls": "face pull",
        "deadlifts": "deadlift", "dumbell": "dumbbell", "dumbells": "dumbbell", "dumbbells": "dumbbell", "barbells": "barbell", "kettlebells": "kettlebell",
        "benchpress": "bench press", "dead-lift": "deadlift", "hyperextensions": "hyperextension", "machines": "machine", "cables": "cable",
    ]
    /// Gym names that mean one library exercise. True when nobody would argue.
    private static let known: [String: (String, Bool)] = [
        "deadlift": ("barbell-deadlift", true), "bench": ("barbell-bench-press", true), "flat bench press": ("barbell-bench-press", true), "barbell bench": ("barbell-bench-press", true),
        "incline bench": ("barbell-incline-press", false), "incline bench press": ("barbell-incline-press", false), "incline press": ("dumbbell-incline-press", false),
        "incline dumbbell bench press": ("dumbbell-incline-press", true), "incline dumbbell bench": ("dumbbell-incline-press", true), "incline barbell bench press": ("barbell-incline-press", true),
        "row": ("barbell-row", false), "barbell row": ("barbell-row", true), "bent over barbell row": ("barbell-row", true), "cable row": ("seated-cable-row", true),
        "curl": ("dumbbell-curl", false), "fly": ("cable-fly", false), "shoulder press": ("dumbbell-shoulder-press", false), "military press": ("barbell-overhead-press", true),
        "lunge": ("walking-lunge", false), "calf raise": ("standing-calf-raise", false), "leg curl": ("lying-leg-curl", false), "dip": ("parallel-bar-dip", true),
        "stiff leg deadlift": ("barbell-rdl", false), "sldl": ("barbell-rdl", false), "lateral raise": ("dumbbell-lateral-raise", false), "side lateral raise": ("dumbbell-lateral-raise", true),
        "run": ("outdoor-run", false), "jog": ("outdoor-run", false), "walk": ("outdoor-walk", false), "treadmill": ("treadmill-run", false), "incline treadmill": ("treadmill-walk", true),
        "bike": ("stationary-bike", false), "cycling": ("stationary-bike", false), "stairmaster": ("stair-climber", true), "assault bike": ("air-bike", true), "row machine": ("rowing-machine", false),
        "triceps extension": ("triceps-pushdown", false), "rear delt fly": ("dumbbell-rear-delt-fly", true), "hip thrust": ("barbell-hip-thrust", true), "leg raise": ("hanging-leg-raise", false),
    ]
    private static let equipmentWords: Set<String> = ["dumbbell", "barbell", "kettlebell", "cable", "band", "machine", "smith", "bodyweight"]
    /// Extra words that do not change which lift is meant.
    private static let harmless: Set<String> = ["heavy", "light", "strict", "the", "a", "an", "my", "some", "main", "work", "working", "finisher", "warm", "up", "bodyweight", "standard", "regular", "weighted"]

    static func words(_ s: String) -> [String] {
        let folded = ExerciseSearch.fold(String(s.prefix(100))).replacingOccurrences(of: "'", with: "")
        return folded.split { !$0.isLetter && !$0.isNumber }.prefix(12).flatMap { w -> [String] in
            var t = String(w)
            if let full = abbreviations[t] { return full.split(separator: " ").map(String.init) }
            // Plurals.
            if t.count > 3 && t.hasSuffix("s") && !t.hasSuffix("ss") && t != "biceps" && t != "triceps" && t != "abs" {
                t = t.hasSuffix("sses") ? String(t.dropLast(2)) : String(t.dropLast())
            }
            return (abbreviations[t] ?? t).split(separator: " ").map(String.init)
        }
    }
    private static func name(_ s: String) -> Name {
        let w = words(s)
        return Name(words: w, key: w.joined(separator: " "), set: Set(w))
    }

    init(library: [Exercise], owned: [Equipment]?) {
        items = library.map { e in
            let names = ([e.name] + (e.aliases ?? [])).map(Self.name)
            let has = owned.map { list in e.equipment.allSatisfy { $0 == .bodyweight || list.contains($0) } } ?? true
            var gear = Set(e.equipment.map(\.rawValue))
            for n in names { gear.formUnion(n.set.intersection(Self.equipmentWords)) }
            return Item(id: e.id, names: names, rank: ExerciseSearch.common[e.id] ?? 999, owned: has, equipment: gear)
        }
        cardio = Set(library.filter(\.isCardio).map(\.id))
        vocabulary = Set(items.flatMap { $0.names.flatMap(\.words) })
    }

    mutating func match(_ typed: String) -> ExerciseMatch {
        if let hit = cache[typed] { return hit }
        let result = find(typed)
        cache[typed] = result
        return result
    }

    private func find(_ typed: String) -> ExerciseMatch {
        let query = Self.words(typed)
        guard !query.isEmpty, query.count <= 8 else { return ExerciseMatch(id: nil, confidence: .none, alternatives: [], looksLikeExercise: false) }
        let key = query.joined(separator: " "), set = Set(query)
        let gear = set.intersection(Self.equipmentWords)
        let looks = query.contains { vocabulary.contains($0) }

        /// Lower is better: how well it fits, then whether the lifter has the equipment, then how common it is.
        var scored: [(tier: Int, extra: Int, owned: Int, rank: Int, index: Int)] = []
        var near: [(hits: Int, rank: Int, index: Int)] = []
        for (index, item) in items.enumerated() {
            var best: (Int, Int)?
            // "dumbbell" in the text rules out a lift done without one.
            let clash = !gear.allSatisfy { item.equipment.contains($0) }
            for (n, name) in item.names.enumerated() {
                var found: (Int, Int)?
                if name.key == key { found = (n == 0 ? 0 : 1, 0) }
                else if name.set == set { found = (2, 0) }
                else if clash { found = nil }
                else if set.isSubset(of: name.set) { found = (3, name.set.count - set.count) }
                else if name.set.isSubset(of: set) {
                    let more = set.subtracting(name.set).subtracting(Self.equipmentWords)
                    found = (more.isSubset(of: Self.harmless) ? 3 : 4, set.count - name.set.count)
                } else if query.count == name.words.count && zip(query, name.words).allSatisfy({ Self.close($0, $1) }) { found = (5, 0) }
                if let f = found, best == nil || f < best! { best = f }
            }
            if let b = best { scored.append((b.0, b.1, item.owned ? 0 : 1, item.rank, index)) }
            else if let hits = item.names.map({ $0.set.intersection(set).count }).max(), hits > 0 { near.append((hits, item.rank, index)) }
        }
        scored.sort { ($0.tier, $0.owned, $0.rank, $0.extra, $0.index) < ($1.tier, $1.owned, $1.rank, $1.extra, $1.index) }
        near.sort { (-$0.hits, $0.rank, $0.index) < (-$1.hits, $1.rank, $1.index) }
        var ids = scored.map { items[$0.index].id }
        ids += near.map { items[$0.index].id }

        func result(_ id: String?, _ c: MatchConfidence) -> ExerciseMatch {
            ExerciseMatch(id: id, confidence: c, alternatives: Array(ids.filter { $0 != id }.prefix(4)), looksLikeExercise: looks)
        }
        if let top = scored.first, top.tier == 0 { return result(items[top.index].id, .sure) }
        if let pick = Self.known[key], items.contains(where: { $0.id == pick.0 }) { return result(pick.0, pick.1 ? .sure : .check) }
        guard let top = scored.first else {
            // A typo in one of the short gym names.
            let near = Self.known.keys.sorted().first { k in
                let w = k.split(separator: " ").map(String.init)
                return w.count == query.count && zip(query, w).allSatisfy { Self.close($0, $1) }
            }
            if let near, let pick = Self.known[near], items.contains(where: { $0.id == pick.0 }) { return result(pick.0, .check) }
            return result(nil, .none)
        }
        let id = items[top.index].id
        switch top.tier {
        case 1, 2: return result(id, .sure)
        case 3:
            // The words fit exactly one exercise.
            let fits = scored.filter { $0.tier <= 3 }.count
            return result(id, fits == 1 && query.count > 1 ? .sure : .check)
        case 4:
            // Extra words: only a multi-word lift is worth offering.
            let fits = items[top.index].names.contains { $0.set.isSubset(of: set) && (top.extra <= 2 || $0.words.count > 1) }
            return fits ? result(id, .check) : result(nil, .none)
        default: return result(id, .check)
        }
    }

    /// Equal, or one letter added, dropped, changed or swapped in a word of four or more.
    static func close(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        guard a.count >= 4, a.count <= 20, b.count <= 20, abs(a.count - b.count) <= 1 else { return false }
        let x = Array(a), y = Array(b)
        var i = 0
        while i < min(x.count, y.count) && x[i] == y[i] { i += 1 }
        if x.count == y.count {
            if x[(i + 1)...] == y[(i + 1)...] { return true }
            return i + 1 < x.count && x[i] == y[i + 1] && x[i + 1] == y[i] && x[(i + 2)...] == y[(i + 2)...]
        }
        return x.count > y.count ? x[(i + 1)...] == y[i...] : x[i...] == y[(i + 1)...]
    }
}
