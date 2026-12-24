import SwiftUI
import PlatewiseKit

/// Pushed onto a NavigationStack to open one finished workout.
struct HistoryRoute: Hashable { let id: String }

/// Personal records are worked out once per change to history and shared by History, the detail screen and Progress.
@MainActor
enum HistoryRecords {
    private static var sessions: [Session] = []
    private static var library: [Exercise] = []
    private static var records: [PersonalRecord] = []

    static func all(_ model: AppModel) -> [PersonalRecord] {
        // Comparing unchanged arrays is instant, so this is cheap to call again.
        if sessions != model.sessions || library != model.library {
            sessions = model.sessions
            library = model.library
            records = Coach.personalRecords(sessions, library: library)
        }
        return records
    }
}

enum HistoryText {
    static func minutes(_ s: Session) -> Int { max(0, Int((((s.endedAt ?? s.startedAt) - s.startedAt) / 60_000).rounded())) }
    static func duration(_ min: Int) -> String { min < 60 ? "\(min) min" : "\(min / 60) h \(min % 60) min" }
    static func day(_ t: Millis) -> String { t.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()) }
    static func longDay(_ t: Millis) -> String { t.date.formatted(.dateTime.month(.abbreviated).day().year()) }
    static func month(_ d: Date) -> String { d.formatted(.dateTime.month(.wide).year()) }

    static func load(_ kg: Double, _ unit: WeightUnit, _ loading: Loading?) -> String {
        if loading == .bodyweight { return kg > 0 ? "\(weightText(kg, unit)) added" : "Bodyweight" }
        return weightText(kg, unit) + (loading == .perHand ? " in each hand" : "")
    }
    static func reps(_ n: Int, _ ex: Exercise?) -> String { ex?.measure == .seconds ? plural(n, "second") : plural(n, "rep") }
    static func set(_ kg: Double, _ reps: Int, _ unit: WeightUnit, _ ex: Exercise?, distance: Double? = nil) -> String {
        if ex?.isCardio == true { return Cardio.setText(seconds: reps, meters: distance, ex, unit, pace: true) }
        return "\(load(kg, unit, ex?.loading)), \(self.reps(reps, ex))"
    }
    static func typeName(_ t: SetType) -> String {
        switch t {
        case .warmup: "Warm-up"
        case .working: "Working"
        case .drop: "Drop set"
        case .failure: "To failure"
        }
    }
    static let fatigue = ["Fresh", "Good", "Tired", "Very tired", "Worn out"]

    /// Saved notes carry the weights and distances of the day; show them in the unit chosen now.
    static func inUnit(_ text: String, _ unit: WeightUnit) -> String {
        guard let pattern = try? NSRegularExpression(pattern: "(\\d+(?:\\.\\d+)?) (lb|kg)\\b") else { return text }
        let source = text as NSString
        var out = text
        // Last match first, so earlier positions stay valid.
        for match in pattern.matches(in: text, range: NSRange(location: 0, length: source.length)).reversed() {
            guard let value = Double(source.substring(with: match.range(at: 1))),
                  let from = WeightUnit(rawValue: source.substring(with: match.range(at: 2))),
                  from != unit,
                  let range = Range(match.range, in: out) else { continue }
            out.replaceSubrange(range, with: weightText(toKg(value, from), unit))
        }
        return Cardio.inUnit(out, unit)
    }
}

/// Everything the History screen shows, built once per change.
struct HistorySummary {
    struct Row: Identifiable {
        let id: String
        let name: String
        let startedAt: Millis
        let detail: String
        let records: Int
        let watch: Bool
        let minutes: Int
    }
    struct Month: Identifiable {
        let id: Date
        var rows: [Row]
    }
    var months: [Month] = []
    /// Keyed by the start of the day.
    var byDay: [Date: [Row]] = [:]

    init() {}

    @MainActor init(model: AppModel) {
        var counts: [String: Int] = [:]
        for r in HistoryRecords.all(model) { counts[r.sessionId, default: 0] += 1 }
        let calendar = Calendar.current
        for s in model.sessions {
            let sets = model.totals(s).sets
            let row = Row(id: s.id, name: s.name, startedAt: s.startedAt,
                          detail: "\(HistoryText.duration(HistoryText.minutes(s))), \(plural(sets, "set"))",
                          records: counts[s.id] ?? 0, watch: s.source == "watch", minutes: HistoryText.minutes(s))
            let date = s.startedAt.date
            byDay[calendar.startOfDay(for: date), default: []].append(row)
            let month = calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
            if months.last?.id == month { months[months.count - 1].rows.append(row) }
            else { months.append(Month(id: month, rows: [row])) }
        }
    }
}
