import Foundation

/// Workout history from a Strong or Hevy CSV export. Reading changes nothing; `AppModel.importWorkouts` saves.
///
/// Column sets seen in public sample exports (December 2026):
/// - Strong: Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE
/// - Strong, semicolons: Date;Workout Name;Exercise Name;Set Order;Weight;Weight Unit;Reps;RPE;Distance;Distance Unit;Seconds;Notes;Workout Notes;Workout Duration
/// - Strong, newer: Workout #;Date;Workout Name;Duration (sec);Exercise Name;Set Order;Weight (kg);Reps;RPE;Distance (meters);Seconds;Notes;Workout Notes
/// - Hevy: title,start_time,end_time,description,exercise_title,superset_id,exercise_notes,set_index,set_type,weight_lbs or weight_kg,reps,distance_km or distance_miles,duration_seconds,rpe
public enum WorkoutImport {
    public enum Source: String, Sendable { case strong = "Strong", hevy = "Hevy" }
    public struct Failure: LocalizedError, Equatable { public var message: String; public var errorDescription: String? { message } }

    public struct Options: Sendable {
        /// Used only when the file does not say which unit its weights are in.
        public var unit: WeightUnit
        /// For dates like 03/04/2024 when no date in the file settles the order.
        public var dayFirst: Bool
        public var timeZone: TimeZone
        public init(unit: WeightUnit, dayFirst: Bool = WorkoutImport.localeIsDayFirst(), timeZone: TimeZone = .current) {
            self.unit = unit; self.dayFirst = dayFirst; self.timeZone = timeZone
        }
    }

    public struct Row: Hashable, Sendable {
        public var type: SetType
        public var weightKg: Double
        public var reps: Int
        public var seconds: Int
        public var rir: Int?
        /// 0 when the file gives none.
        public var meters: Double = 0
    }
    public struct Block: Sendable { public var name: String; public var note: String; public var sets: [Row] }
    public struct Workout: Sendable, Identifiable {
        /// Made from the app, the written date and the name, so the same file always gives the same ids.
        public var id: String
        public var name: String
        public var start: Millis
        public var end: Millis
        public var note: String
        public var blocks: [Block]
    }

    public struct ParsedFile: Sendable {
        public var source: Source
        /// Oldest first.
        public var workouts: [Workout]
        /// True when the file does not name a weight unit, so the chosen one was used.
        public var unitAssumed: Bool
        /// True when day and month could be swapped, so `Options.dayFirst` decided.
        public var dateOrderAssumed: Bool
        public var skippedRows: Int
    }

    /// One exercise name from the file and what it looks like in the library.
    public struct NameMatch: Identifiable, Sendable {
        /// The name's folded form. Also the key for the lifter's choices.
        public var id: String
        public var name: String
        public var setCount: Int
        /// Set only when the name is certain.
        public var matched: String?
        /// Likely library exercises when not certain. Never applied without being picked.
        public var suggestions: [String]
        /// What is created when nothing is picked.
        public var newExercise: Exercise
    }

    public struct Plan: Sendable {
        public var source: Source
        public var unitAssumed: Bool
        public var dateOrderAssumed: Bool
        public var skippedRows: Int
        /// Only workouts that are not already on this device, oldest first.
        public var workouts: [Workout]
        public var duplicates: Int
        public var names: [NameMatch]
        public var setCount: Int { workouts.reduce(0) { n, w in n + w.blocks.reduce(0) { $0 + $1.sets.count } } }
        public var first: Millis? { workouts.first?.start }
        public var last: Millis? { workouts.last?.start }
        public var matched: [NameMatch] { names.filter { $0.matched != nil } }
        public var unsure: [NameMatch] { names.filter { $0.matched == nil && !$0.suggestions.isEmpty } }
        public var unknown: [NameMatch] { names.filter { $0.matched == nil && $0.suggestions.isEmpty } }
    }

    /// What the lifter decided for a name, when it differs from the plan.
    public enum Choice: Hashable, Sendable { case use(String), createNew }

    /// What an import added, so it can be taken back.
    public struct Receipt: Hashable, Sendable {
        public var sessionIds: [String]
        public var exerciseIds: [String]
    }

    public static let maxBytes = 50 * 1024 * 1024

    public static func localeIsDayFirst(_ locale: Locale = .current) -> Bool {
        let f = DateFormatter.dateFormat(fromTemplate: "Md", options: 0, locale: locale) ?? "d/M"
        guard let d = f.firstIndex(of: "d"), let m = f.firstIndex(where: { $0 == "M" || $0 == "L" }) else { return true }
        return d < m
    }

    // MARK: Reading

    public static func parse(_ data: Data, options: Options) throws -> ParsedFile {
        guard data.count <= maxBytes else { throw Failure(message: "This file is too large to import.") }
        let notOurs = Failure(message: "This does not look like a Strong or Hevy CSV export.")
        var reader = CSVReader(bytes: utf8Bytes(data))
        guard let header = reader.next() else { throw notOurs }
        let columns = header.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        func col(_ names: String...) -> Int? { names.lazy.compactMap { columns.firstIndex(of: $0) }.first }

        let source: Source
        if col("exercise_title") != nil && col("start_time") != nil { source = .hevy }
        else if col("exercise name") != nil && col("date") != nil && col("set order") != nil { source = .strong }
        else { throw notOurs }
        let hevy = source == .hevy

        let cDate = col(hevy ? "start_time" : "date"), cEnd = col("end_time"), cTitle = col(hevy ? "title" : "workout name"), cNumber = col("workout #")
        let cExercise = col(hevy ? "exercise_title" : "exercise name"), cSet = col(hevy ? "set_type" : "set order")
        let cKg = col("weight_kg", "weight (kg)"), cLb = col("weight_lbs", "weight_lb", "weight (lbs)", "weight (lb)"), cPlain = col("weight"), cRowUnit = col("weight unit")
        let cReps = col("reps"), cSeconds = col("duration_seconds", "seconds"), cRPE = col("rpe")
        let cKm = col("distance_km", "distance (km)"), cMiles = col("distance_miles", "distance (miles)", "distance (mi)")
        let cMeters = col("distance_meters", "distance (meters)", "distance (m)"), cDistance = col("distance"), cDistanceUnit = col("distance unit")
        let cNote = col("exercise_notes", "notes"), cWorkoutNote = col("description", "workout notes")
        let cDuration = col("duration", "workout duration", "duration (sec)")
        guard cReps != nil || cSeconds != nil, cKg != nil || cLb != nil || cPlain != nil else { throw notOurs }

        // Day and month order is decided by the whole file, so collect the distinct dates first.
        var rows: [[String]] = []
        rows.reserveCapacity(data.count / 90)
        var dates = Set<String>()
        while let r = reader.next() {
            rows.append(r)
            if let i = cDate, i < r.count { dates.insert(r[i]) }
            if rows.count > 500_000 { throw Failure(message: "This file is too large to import.") }
        }
        if reader.unterminated { throw Failure(message: "This file is cut off or damaged. Export it again.") }

        var clock = DateReader(dates: dates, options: options)
        var unitAssumed = false, skipped = 0
        var order: [String] = []
        var byKey: [String: Workout] = [:]

        for r in rows {
            func at(_ i: Int?) -> String { guard let i, i < r.count else { return "" }; return r[i].trimmingCharacters(in: .whitespacesAndNewlines) }
            let exercise = String(at(cExercise).prefix(200))
            let written = at(cDate)
            guard !exercise.isEmpty, let start = clock.read(written) else { skipped += 1; continue }

            let mark = at(cSet).lowercased()
            let type: SetType
            if hevy {
                type = mark == "warmup" ? .warmup : mark == "dropset" ? .drop : mark == "failure" ? .failure : .working
            } else if mark == "w" { type = .warmup } else if mark == "d" { type = .drop } else if mark == "f" { type = .failure }
            else if number(mark) != nil { type = .working }
            else { skipped += 1; continue } // "Rest Timer" and "Note" rows are not sets.

            let reps = clampedInt(number(at(cReps)) ?? 0), seconds = clampedInt(number(at(cSeconds)) ?? 0)
            // A bare distance goes with the weight unit, like the app that wrote it does.
            var meters = 0.0
            if let v = number(at(cMeters)) { meters = v }
            else if let v = number(at(cKm)) { meters = v * DistanceUnit.km.meters }
            else if let v = number(at(cMiles)) { meters = v * DistanceUnit.mi.meters }
            else if let v = number(at(cDistance)), v > 0 {
                let u = at(cDistanceUnit).lowercased()
                if u == "m" || u.hasPrefix("met") { meters = v }
                else if u.hasPrefix("k") { meters = v * DistanceUnit.km.meters }
                else if u.hasPrefix("mi") { meters = v * DistanceUnit.mi.meters }
                else { meters = v * (options.unit == .kg ? DistanceUnit.km : .mi).meters; unitAssumed = true }
            }
            meters = Cardio.clean(meters) ?? 0
            // A distance alone says something about a run, but not about a carry.
            guard reps > 0 || seconds > 0 || (meters > 0 && Cardio.kind(named: exercise) != nil), reps <= 10_000, seconds <= 100_000 else { skipped += 1; continue }

            var weight = 0.0, unit = options.unit
            if let v = number(at(cKg)) { weight = v; unit = .kg }
            else if let v = number(at(cLb)) { weight = v; unit = .lb }
            else if let v = number(at(cPlain)) {
                weight = v
                let u = at(cRowUnit).lowercased()
                if u.hasPrefix("k") { unit = .kg } else if u.hasPrefix("l") { unit = .lb } else if v != 0 { unitAssumed = true }
            }
            weight = min(5000, max(-2000, weight))

            var rir: Int?
            if type != .warmup, let rpe = number(at(cRPE)), rpe >= 1, rpe <= 10 { rir = Int((10 - rpe).rounded(.down)) }

            let title = String(at(cTitle).prefix(200))
            let name = title.isEmpty ? "Imported workout" : title
            let key = "\(source.rawValue)|\(at(cNumber))|\(written)|\(name)"
            if byKey[key] == nil {
                var end = start
                if let e = clock.read(at(cEnd)), e >= start { end = e }
                else { end = start + Double(durationSeconds(at(cDuration))) * 1000 }
                order.append(key)
                byKey[key] = Workout(id: "import-" + hash(key), name: name, start: start, end: end, note: "", blocks: [])
            }
            let note = at(cNote), workoutNote = at(cWorkoutNote)
            let set = Row(type: type, weightKg: toKg(weight, unit), reps: max(0, reps), seconds: max(0, seconds), rir: rir, meters: meters)
            byKey[key]!.append(set, exercise: exercise, note: note, workoutNote: workoutNote)
        }

        let workouts = order.compactMap { byKey[$0] }.sorted { ($0.start, $0.name) < ($1.start, $1.name) }
        guard !workouts.isEmpty else { throw Failure(message: "There are no lifting sets in this file.") }
        return ParsedFile(source: source, workouts: workouts, unitAssumed: unitAssumed, dateOrderAssumed: clock.assumed, skippedRows: skipped)
    }

    // MARK: Planning

    /// Compares a parsed file with what is already here.
    public static func plan(_ file: ParsedFile, existing: [Session], library: [Exercise]) -> Plan {
        let ids = Set(existing.map(\.id))
        let sameName = Set(existing.map { "\(minute($0.startedAt))|\($0.name.lowercased())" })
        let fresh = file.workouts.filter { !ids.contains($0.id) && !sameName.contains("\(minute($0.start))|\($0.name.lowercased())") }

        var order: [String] = [], shown: [String: String] = [:], count: [String: Int] = [:], timed: [String: Bool] = [:], weighted: [String: Bool] = [:], far: [String: Bool] = [:]
        for w in fresh {
            for b in w.blocks {
                let k = ExerciseNameMatcher.key(b.name)
                if shown[k] == nil { order.append(k); shown[k] = b.name; timed[k] = true }
                count[k, default: 0] += b.sets.count
                if b.sets.contains(where: { $0.reps > 0 }) { timed[k] = false }
                if b.sets.contains(where: { $0.weightKg != 0 }) { weighted[k] = true }
                if b.sets.contains(where: { $0.meters > 0 }) { far[k] = true }
            }
        }
        let matcher = ExerciseNameMatcher(library: library)
        let names = order.map { k -> NameMatch in
            let name = shown[k]!, isTimed = timed[k] == true
            var found = matcher.match(name)
            var suggestions: [String] = []
            // Time without reps, and a cardio name or a distance covered without a weight.
            let isCardio = isTimed && (Cardio.kind(named: name) != nil || (far[k] == true && weighted[k] != true))
            // Reps and seconds are not interchangeable.
            if let id = found, let e = matcher.byId[id], (e.measure == .seconds) != isTimed { found = nil; suggestions = [id] }
            if found == nil { for s in matcher.suggestions(name) where !suggestions.contains(s) && (isTimed || matcher.byId[s]?.isCardio != true) { suggestions.append(s) } }
            return NameMatch(id: k, name: name, setCount: count[k] ?? 0, matched: found, suggestions: Array(suggestions.prefix(4)),
                             newExercise: newExercise(name, key: k, timed: isTimed, weighted: weighted[k] == true, cardio: isCardio))
        }
        return Plan(source: file.source, unitAssumed: file.unitAssumed, dateOrderAssumed: file.dateOrderAssumed, skippedRows: file.skippedRows,
                    workouts: fresh, duplicates: file.workouts.count - fresh.count, names: names.sorted { $0.setCount > $1.setCount })
    }

    static func newExercise(_ name: String, key: String, timed: Bool, weighted: Bool, cardio: Bool = false) -> Exercise {
        let words = Set(key.split(separator: " ").map(String.init))
        let eq = ExerciseNameMatcher.equipment(in: words)
        let loading: Loading
        switch eq {
        case _ where cardio: loading = .bodyweight
        case .barbell: loading = .barbell
        case .dumbbell: loading = .perHand
        case .machine, .cable: loading = .stack
        case .bodyweight: loading = .bodyweight
        default: loading = weighted ? .single : .bodyweight
        }
        return Exercise(id: "custom-" + hash(key), name: name, pattern: .isolation, primary: [], equipment: eq.map { [$0] } ?? [],
                        loading: loading, measure: timed ? .seconds : .reps, compound: false, custom: true, cardio: cardio ? true : nil)
    }

    /// Turns a planned workout into a finished session.
    static func session(_ w: Workout, exercise: (String) -> Exercise) -> Session {
        var entries: [SessionExercise] = []
        var n = 0
        for (i, b) in w.blocks.enumerated() {
            let ex = exercise(b.name)
            let sets = b.sets.compactMap { r -> SetLog? in
                let amount = ex.measure == .seconds ? (r.seconds > 0 ? r.seconds : r.reps) : (r.reps > 0 ? r.reps : r.seconds)
                n += 1
                if ex.isCardio {
                    return SetLog(id: "\(w.id)-s\(n)", type: r.type, weightKg: 0, reps: amount, done: true, completedAt: w.start + Double(n), distanceM: r.meters)
                }
                return SetLog(id: "\(w.id)-s\(n)", type: r.type, weightKg: r.weightKg, reps: amount, rir: r.rir, done: true, completedAt: w.start + Double(n))
            }
            entries.append(SessionExercise(id: "\(w.id)-e\(i)", exerciseId: ex.id, note: b.note.isEmpty ? nil : b.note, sets: sets))
        }
        return Session(id: w.id, name: w.name, startedAt: w.start, endedAt: w.end, exercises: entries, note: w.note.isEmpty ? nil : w.note)
    }

    // MARK: Values

    private static func minute(_ t: Millis) -> Int { Int((t / 60_000).rounded(.down)) }

    /// Accepts "62.5", "62,5", "1,234.5" and "1.234,5".
    static func number(_ s: String) -> Double? {
        if s.isEmpty { return nil }
        if let v = Double(s) { return v.isFinite ? v : nil }
        var t = s.replacingOccurrences(of: " ", with: "")
        if let comma = t.lastIndex(of: ",") {
            if let dot = t.lastIndex(of: "."), dot > comma { t = t.replacingOccurrences(of: ",", with: "") }
            else { t = t.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".") }
        }
        guard let v = Double(t), v.isFinite else { return nil }
        return v
    }

    /// "1h 5m", "45m", "1:05:00" or plain seconds.
    static func durationSeconds(_ s: String) -> Int {
        if let v = number(s) { return min(172_800, max(0, clampedInt(v))) }
        // Capped at every step: a damaged file must not overflow.
        if s.contains(":") { return s.split(separator: ":").reduce(0) { min(172_800, $0 * 60 + min(172_800, max(0, Int($1) ?? 0))) } }
        var total = 0, digits = 0
        for c in s.lowercased() {
            if let d = c.wholeNumberValue { digits = min(1_000_000, digits * 10 + d) }
            else if c == "h" { total += digits * 3600; digits = 0 }
            else if c == "m" { total += digits * 60; digits = 0 }
            else if c == "s" { total += digits; digits = 0 }
        }
        return min(172_800, total)
    }

    static func hash(_ s: String) -> String {
        var a: UInt64 = 0xcbf29ce484222325
        for b in s.utf8 { a = (a ^ UInt64(b)) &* 0x100000001b3 }
        return String(a, radix: 36)
    }

    private static func utf8Bytes(_ data: Data) -> [UInt8] {
        var bytes = [UInt8](data)
        if bytes.starts(with: [0xFF, 0xFE]) || bytes.starts(with: [0xFE, 0xFF]) {
            bytes = Array((String(data: data, encoding: .utf16) ?? "").utf8)
        } else if String(data: data, encoding: .utf8) == nil {
            // A file saved again by a spreadsheet may no longer be UTF-8.
            bytes = Array((String(data: data, encoding: .isoLatin1) ?? "").utf8)
        }
        if bytes.starts(with: [0xEF, 0xBB, 0xBF]) { bytes.removeFirst(3) }
        return bytes
    }
}

extension WorkoutImport.Workout {
    mutating func append(_ set: WorkoutImport.Row, exercise: String, note: String, workoutNote: String) {
        if blocks.last?.name != exercise { blocks.append(.init(name: exercise, note: "", sets: [])) }
        let i = blocks.count - 1
        blocks[i].sets.append(set)
        if blocks[i].note.isEmpty && !note.isEmpty { blocks[i].note = String(note.prefix(5000)) }
        if self.note.isEmpty && !workoutNote.isEmpty { self.note = String(workoutNote.prefix(5000)) }
    }
}

/// RFC 4180, one row at a time, over raw bytes. The delimiter (comma, semicolon or tab) comes from the first line.
struct CSVReader {
    private let bytes: [UInt8]
    private var i = 0
    private let delimiter: UInt8
    private(set) var unterminated = false

    init(bytes: [UInt8]) {
        self.bytes = bytes
        var counts: [UInt8: Int] = [:], quoted = false
        for b in bytes {
            if b == 34 { quoted.toggle() }
            else if !quoted && (b == 10 || b == 13) { break }
            else if !quoted && (b == 44 || b == 59 || b == 9) { counts[b, default: 0] += 1 }
        }
        delimiter = counts.max { $0.value < $1.value }?.key ?? 44
    }

    /// Blank lines are skipped.
    mutating func next() -> [String]? {
        while i < bytes.count {
            var row: [String] = [], field: [UInt8] = []
            var quoted = false
            row.reserveCapacity(16)
            while i < bytes.count {
                let c = bytes[i]
                if quoted {
                    if c != 34 { field.append(c) }
                    else if i + 1 < bytes.count && bytes[i + 1] == 34 { field.append(34); i += 1 }
                    else { quoted = false }
                } else if c == 34 && field.isEmpty { quoted = true }
                else if c == delimiter { row.append(String(decoding: field, as: UTF8.self)); field.removeAll(keepingCapacity: true) }
                else if c == 10 || c == 13 { break }
                else { field.append(c) }
                i += 1
            }
            if quoted { unterminated = true; return nil }
            if i < bytes.count { i += bytes[i] == 13 && i + 1 < bytes.count && bytes[i + 1] == 10 ? 2 : 1 }
            if row.isEmpty && field.isEmpty { continue }
            row.append(String(decoding: field, as: UTF8.self))
            return row
        }
        return nil
    }
}

/// Dates as Strong, Hevy and spreadsheets write them. Times without a zone are local.
private struct DateReader {
    private var calendar: Calendar
    private let dayFirst: Bool
    private(set) var assumed = false
    private var cache: [String: Millis?] = [:]

    private static let months: [String: Int] = {
        // English plus the month abbreviations of the other languages these apps ship in.
        let names = ["jan january janv januar ene enero gen gennaio janeiro januari",
                     "feb february févr fév februar febrero febbraio fev fevereiro februari",
                     "mar march mars mär märz mrz marzo março mrt maart",
                     "apr april avr avril abr abril aprile",
                     "may mai mayo mag maggio maio mei",
                     "jun june juin juni junio giu giugno junho",
                     "jul july juil juillet juli julio lug luglio julho",
                     "aug august août aou ago agosto augustus",
                     "sep sept september septembre septiembre set settembre setembro",
                     "oct october octobre okt oktober octubre ott ottobre out outubro",
                     "nov november novembre noviembre novembro",
                     "dec december déc décembre dez dezember dic diciembre dicembre dezembro"]
        var out: [String: Int] = [:]
        for (i, line) in names.enumerated() { for w in line.split(separator: " ") { out[String(w)] = i + 1 } }
        return out
    }()

    init(dates: Set<String>, options: WorkoutImport.Options) {
        var c = Calendar(identifier: .gregorian); c.timeZone = options.timeZone; calendar = c
        // A day above 12 anywhere in the file settles which of 03/04 is the month.
        var first = false, second = false, ambiguous = false
        for d in dates {
            let p = d.split(whereSeparator: { !$0.isNumber && !$0.isLetter })
            guard p.count >= 3, let a = Int(p[0]), let b = Int(p[1]), a <= 31 else { continue }
            if a > 12 { first = true } else if b > 12 { second = true } else if a != b { ambiguous = true }
        }
        dayFirst = first ? true : second ? false : options.dayFirst
        assumed = ambiguous && !first && !second
    }

    mutating func read(_ s: String) -> Millis? {
        if s.isEmpty { return nil }
        if let known = cache[s] { return known }
        let v = parse(s); cache[s] = v; return v
    }

    private func parse(_ s: String) -> Millis? {
        var runs: [Substring] = []
        var start: String.Index?, numeric = false
        for i in s.indices {
            let c = s[i], digit = c.isASCII && c.isNumber, letter = c.isLetter
            if let from = start, !(digit && numeric) && !(letter && !numeric) { runs.append(s[from..<i]); start = nil }
            if start == nil && (digit || letter) { start = i; numeric = digit }
        }
        if let from = start { runs.append(s[from...]) }
        guard runs.count >= 3 else { return nil }

        var year: Int, month: Int, day: Int
        var rest: ArraySlice<Substring>
        if runs[0].count == 4, let y = Int(runs[0]), let m = Int(runs[1]), let d = Int(runs[2]) {
            (year, month, day, rest) = (y, m, d, runs[3...])
        } else if let a = Int(runs[0]), let m = Self.months[runs[1].lowercased()], let y = Int(runs[2]) {
            (year, month, day, rest) = (y, m, a, runs[3...]) // 5 Jan 2026
        } else if let m = Self.months[runs[0].lowercased()], let d = Int(runs[1]), let y = Int(runs[2]) {
            (year, month, day, rest) = (y, m, d, runs[3...]) // Jan 5, 2026
        } else if let a = Int(runs[0]), let b = Int(runs[1]), let y = Int(runs[2]) {
            (year, month, day, rest) = (y, dayFirst ? b : a, dayFirst ? a : b, runs[3...])
        } else { return nil }
        if year < 100 { year += 2000 }
        guard (1970...2100).contains(year), (1...12).contains(month), (1...31).contains(day) else { return nil }

        if rest.first == "T" { rest = rest.dropFirst() }
        var numbers: [Int] = []
        while numbers.count < 3, let f = rest.first, let v = Int(f) { numbers.append(v); rest = rest.dropFirst() }
        var hour = numbers.count > 0 ? numbers[0] : 12
        let minute = numbers.count > 1 ? numbers[1] : 0, second = numbers.count > 2 ? numbers[2] : 0
        let tail = rest.map { $0.lowercased() }
        if tail.first == "pm" || tail.first == "p" { if hour < 12 { hour += 12 } }
        else if tail.first == "am" || tail.first == "a" { if hour == 12 { hour = 0 } }
        guard hour < 24, minute < 60, second < 61 else { return nil }

        var parts = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second)
        // ISO timestamps may carry their own zone: Z or +01:00.
        if s.contains("T"), let zone = Self.zone(s) { parts.timeZone = zone }
        guard let date = calendar.date(from: parts), calendar.component(.month, from: date) == month || parts.timeZone != nil else { return nil }
        return date.ms
    }

    private static func zone(_ s: String) -> TimeZone? {
        if s.hasSuffix("Z") { return TimeZone(secondsFromGMT: 0) }
        let tail = Array(s.suffix(6))
        guard tail.count == 6, tail[0] == "+" || tail[0] == "-", tail[3] == ":", let h = Int(String(tail[1...2])), let m = Int(String(tail[4...5])) else { return nil }
        return TimeZone(secondsFromGMT: (tail[0] == "-" ? -1 : 1) * (h * 3600 + m * 60))
    }
}

// MARK: Matching names

/// Turns "Bench Press (Barbell)" into a library exercise, but only when there is no real doubt.
struct ExerciseNameMatcher {
    let byId: [String: Exercise]
    private let library: [Exercise]
    private let byKey: [String: Exercise]
    private let tokens: [(Exercise, [Set<String>])]

    /// Names Strong and Hevy use that the library calls something else.
    static let known: [String: String] = Dictionary([
        ("Bicep Curl (Dumbbell)", "dumbbell-curl"), ("Bicep Curl (Barbell)", "barbell-curl"), ("Bicep Curl (Cable)", "cable-curl"),
        ("Bent Over Row (Barbell)", "barbell-row"), ("Bent Over Row (Dumbbell)", "dumbbell-row"), ("Dumbbell Row", "dumbbell-row"),
        ("Overhead Press (Barbell)", "barbell-overhead-press"), ("Seated Overhead Press (Dumbbell)", "dumbbell-shoulder-press"),
        ("Incline Bench Press (Barbell)", "barbell-incline-press"), ("Incline Bench Press (Dumbbell)", "dumbbell-incline-press"),
        ("Bench Press - Close Grip (Barbell)", "close-grip-bench-press"),
        ("Squat (Barbell)", "barbell-back-squat"), ("Front Squat (Barbell)", "barbell-front-squat"), ("Squat (Smith Machine)", "smith-squat"),
        ("Romanian Deadlift (Dumbbell)", "dumbbell-rdl"), ("Romanian Deadlift (Barbell)", "barbell-rdl"),
        ("Deadlift (Trap Bar)", "trap-bar-deadlift"), ("Sumo Deadlift (Barbell)", "sumo-deadlift"),
        ("Lat Pulldown (Cable)", "lat-pulldown"), ("Lat Pulldown (Machine)", "machine-pulldown"),
        ("Seated Row (Cable)", "seated-cable-row"), ("Seated Cable Row - V Grip (Cable)", "seated-cable-row"),
        ("Face Pull (Cable)", "face-pull"), ("Triceps Rope Pushdown", "triceps-pushdown"), ("Triceps Pushdown (Cable - Straight Bar)", "triceps-pushdown"),
        ("Leg Extension (Machine)", "leg-extension"), ("Leg Press (Machine)", "leg-press"),
        ("Lying Leg Curl (Machine)", "lying-leg-curl"), ("Seated Leg Curl (Machine)", "seated-leg-curl"),
        ("Chest Press (Machine)", "machine-chest-press"), ("Shoulder Press (Machine)", "machine-shoulder-press"),
        ("Chest Fly (Dumbbell)", "dumbbell-fly"), ("Chest Fly (Machine)", "pec-deck"), ("Cable Fly Crossovers", "cable-fly"), ("Butterfly (Pec Deck)", "pec-deck"),
        ("Lateral Raise (Cable)", "cable-lateral-raise"), ("Lateral Raise (Dumbbell)", "dumbbell-lateral-raise"),
        ("Hammer Curl (Dumbbell)", "hammer-curl"), ("Chest Dip", "parallel-bar-dip"), ("Triceps Dip", "parallel-bar-dip"),
        ("Pull Up (Assisted)", "assisted-pull-up"), ("Dip (Assisted)", "assisted-dip"), ("Chest Dip (Assisted)", "assisted-dip"),
        ("Shrug (Dumbbell)", "dumbbell-shrug"), ("Shrug (Barbell)", "barbell-shrug"),
        ("Hip Thrust (Machine)", "machine-hip-thrust"), ("Hip Abductor (Machine)", "hip-abduction-machine"), ("Hip Adductor (Machine)", "hip-adduction-machine"),
        ("Seated Calf Raise (Machine)", "seated-calf-raise"), ("Standing Calf Raise (Machine)", "machine-calf-raise"),
        ("Bulgarian Split Squat (Dumbbell)", "bulgarian-split-squat"), ("Lunge (Dumbbell)", "dumbbell-reverse-lunge"),
        ("Goblet Squat (Kettlebell)", "kettlebell-goblet-squat"), ("T Bar Row", "t-bar-row"),
        ("Running (Treadmill)", "treadmill-run"), ("Treadmill", "treadmill-run"), ("Running", "outdoor-run"), ("Walking", "outdoor-walk"), ("Hiking", "outdoor-walk"),
        ("Cycling", "outdoor-cycling"), ("Cycling (Indoor)", "stationary-bike"), ("Spinning", "stationary-bike"), ("Rowing (Machine)", "rowing-machine"),
        ("Elliptical Machine", "elliptical"), ("Elliptical Trainer", "elliptical"), ("Stair Machine", "stair-climber"), ("Stair Machine (Steps)", "stair-climber"), ("Stair Machine (Floors)", "stair-climber"), ("Hanging Leg Raise", "hanging-leg-raise"),
    ].map { (key($0.0), $0.1) }, uniquingKeysWith: { a, _ in a })

    static func words(_ s: String) -> [String] {
        let folded = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US"))
        let split = folded.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        var out: [String] = []
        for w in split {
            switch w {
            case "db", "dumbbells": out.append("dumbbell")
            case "bb": out.append("barbell")
            case "pullup", "pullups": out += ["pull", "up"]
            case "pushup", "pushups": out += ["push", "up"]
            case "chinup", "chinups": out += ["chin", "up"]
            case "rdl": out += ["romanian", "deadlift"]
            default: out.append(w.count > 3 && w.hasSuffix("s") && !w.hasSuffix("ss") ? String(w.dropLast()) : w)
            }
        }
        return out
    }
    /// Word order does not matter: "Bench Press (Barbell)" equals "Barbell bench press".
    static func key(_ s: String) -> String {
        let k = words(s).sorted().joined(separator: " ")
        return k.isEmpty ? s.lowercased() : k
    }
    static func equipment(in words: Set<String>) -> Equipment? {
        let order: [(String, Equipment)] = [("barbell", .barbell), ("dumbbell", .dumbbell), ("cable", .cable), ("machine", .machine), ("kettlebell", .kettlebell), ("band", .band), ("bodyweight", .bodyweight)]
        return order.first { words.contains($0.0) }?.1
    }

    init(library: [Exercise]) {
        self.library = library
        byId = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var keys: [String: Exercise] = [:]
        // Names before aliases, so an alias never takes a name's place.
        for e in library where keys[Self.key(e.name)] == nil { keys[Self.key(e.name)] = e }
        for e in library { for a in e.aliases ?? [] where keys[Self.key(a)] == nil { keys[Self.key(a)] = e } }
        byKey = keys
        tokens = library.map { e in (e, ([e.name] + (e.aliases ?? [])).map { Set(Self.words($0)) }) }
    }

    /// "Squat (Barbell)" -> ("Squat", barbell). Nil equipment when the brackets say something else.
    private func split(_ name: String) -> (base: String, equipment: Equipment?) {
        guard name.hasSuffix(")"), let open = name.lastIndex(of: "(") else { return (name, nil) }
        let inside = Self.words(String(name[name.index(after: open)...]))
        let eq = inside.count == 1 ? Self.equipment(in: Set(inside)) : nil
        return eq == nil ? (name, nil) : (String(name[..<open]), eq)
    }

    func match(_ name: String) -> String? {
        let k = Self.key(name)
        // A lifter's own exercise with exactly this name wins over the built-in guesses.
        if let e = byKey[k], e.custom == true { return e.id }
        if let id = Self.known[k], byId[id] != nil { return id }
        if let e = byKey[k] { return e.id }
        // Accept the plain name only if that exercise really uses the equipment in brackets.
        let (base, eq) = split(name)
        if let eq, let e = byKey[Self.key(base)], e.equipment.contains(eq) { return e.id }
        return nil
    }

    func suggestions(_ name: String) -> [String] {
        let (base, eq) = split(name)
        let want = Set(Self.words(name)), plain = Set(Self.words(base))
        guard !want.isEmpty else { return [] }
        func fits(_ e: Exercise) -> Bool { eq.map { e.equipment.contains($0) } ?? true }
        var scored: [(Double, String, String)] = []
        for (e, names) in tokens where fits(e) {
            let best = names.map { n -> Double in
                let all = n.union(want).count, shared = n.intersection(want).count
                let whole = all == 0 ? 0 : Double(shared) / Double(all)
                // Every word of the plain name is in this exercise's name.
                return !plain.isEmpty && plain.isSubset(of: n) ? max(whole, 0.6) : whole
            }.max() ?? 0
            if best >= 0.5 { scored.append((-best, e.name, e.id)) }
        }
        var out = scored.sorted { ($0.0, $0.1) < ($1.0, $1.1) }.prefix(4).map(\.2)
        // The app's own search also forgives a typo.
        for e in ExerciseSearch.find(base.trimmingCharacters(in: .whitespaces), in: library).prefix(8) where out.count < 4 && fits(e) && !out.contains(e.id) { out.append(e.id) }
        return out
    }
}

// MARK: Saving

public extension AppModel {
    /// Reads the file and compares it with what is here. Changes nothing.
    func planImport(_ file: WorkoutImport.ParsedFile) -> WorkoutImport.Plan {
        WorkoutImport.plan(file, existing: sessions + (active.map { [$0] } ?? []), library: library)
    }

    /// Adds the planned workouts. Names without a certain match or a choice become new custom exercises.
    /// Throws, leaving nothing behind, if they could not all be saved.
    @discardableResult func importWorkouts(_ plan: WorkoutImport.Plan, choices: [String: WorkoutImport.Choice] = [:]) throws -> WorkoutImport.Receipt {
        var chosen: [String: Exercise] = [:], fresh: [Exercise] = []
        for n in plan.names {
            var id = n.matched
            switch choices[n.id] {
            case .use(let other): id = other
            case .createNew: id = nil
            case nil: break
            }
            if let id, let e = exercise(id) { chosen[n.id] = e; continue }
            var e = n.newExercise
            // "Create new" for a name that already has a custom exercise needs its own id.
            if let old = exercise(e.id) {
                if old.measure == e.measure { chosen[n.id] = old; continue }
                e.id = "custom-" + uid()
            }
            fresh.append(e); chosen[n.id] = e
        }
        var added: [String] = []
        var receipt = WorkoutImport.Receipt(sessionIds: [], exerciseIds: fresh.map(\.id))
        let earlierError = saveError
        saveError = nil
        quietly {
            for e in fresh { saveCustomExercise(e) }
            // Oldest last is cheapest to insert, so go newest first.
            for w in plan.workouts.reversed() where saveError == nil && session(w.id) == nil {
                let s = WorkoutImport.session(w) { name in chosen[ExerciseNameMatcher.key(name)]! }
                restoreFinished(s); added.append(s.id)
            }
        }
        receipt.sessionIds = added
        if saveError != nil {
            undoImport(receipt)
            saveError = earlierError
            throw WorkoutImport.Failure(message: "There was no room to save these workouts. Nothing was changed.")
        }
        saveError = earlierError
        return receipt
    }

    func undoImport(_ receipt: WorkoutImport.Receipt) {
        quietly {
            for id in receipt.sessionIds { deleteFinished(id) }
            for id in receipt.exerciseIds { deleteCustomExercise(id) }
        }
    }

    /// Tells the platform layers once at the end, not once per workout.
    private func quietly(_ work: () -> Void) {
        let hook = onDataChange
        onDataChange = nil
        work()
        onDataChange = hook
        hook?()
    }
}
