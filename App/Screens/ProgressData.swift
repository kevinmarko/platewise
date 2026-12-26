import SwiftUI
import PlatewiseKit

struct ProgressPoint: Identifiable, Equatable {
    /// The session it came from.
    let id: String
    let date: Date
    let kg: Double
    let weightKg: Double
    let reps: Int
    let record: Bool
}

struct ProgressLift: Identifiable {
    let id: String
    let name: String
    /// Oldest first.
    var points: [ProgressPoint]
}

struct ProgressWeek: Identifiable {
    let id: Date
    let count: Int
}

/// Everything on Progress that reads all of history, built once per change.
struct ProgressSummary {
    var lifts: [ProgressLift] = []
    var weeks: [ProgressWeek] = []
    var recent: [PersonalRecord] = []
    var firstWeek: Millis = weekStart(nowMs())

    init() {}

    @MainActor init(model: AppModel) {
        let records = HistoryRecords.all(model)
        recent = Array(records.sorted { $0.at > $1.at }.prefix(8))
        lifts = Self.lifts(model, records: records)
        weeks = Self.weeks(model.sessions)
        firstWeek = weekStart(model.sessions.last?.startedAt ?? nowMs())
    }

    /// Best estimated 1-rep max per session for every rep-based lift; most trained first.
    @MainActor private static func lifts(_ model: AppModel, records: [PersonalRecord]) -> [ProgressLift] {
        var marked = Set<String>()
        for r in records where r.kind == .e1rm { marked.insert(r.sessionId + "|" + r.exerciseId) }
        var out: [String: ProgressLift] = [:]
        for s in model.sessions.reversed() {
            var best: [String: ProgressPoint] = [:]
            for entry in s.exercises {
                guard let ex = model.exercise(entry.exerciseId), Coach.hasOneRepMax(ex) else { continue }
                for set in entry.sets where Coach.isHardSet(set) {
                    guard let kg = Coach.e1rm(weightKg: set.weightKg, reps: set.reps), kg > (best[ex.id]?.kg ?? 0) else { continue }
                    best[ex.id] = ProgressPoint(id: s.id, date: s.startedAt.date, kg: kg, weightKg: set.weightKg, reps: set.reps,
                                                record: marked.contains(s.id + "|" + ex.id))
                }
            }
            for (exerciseId, point) in best {
                out[exerciseId, default: ProgressLift(id: exerciseId, name: model.name(exerciseId), points: [])].points.append(point)
            }
        }
        return out.values.sorted { a, b in
            a.points.count != b.points.count ? a.points.count > b.points.count : a.name < b.name
        }
    }

    /// The last 12 weeks, oldest first.
    private static func weeks(_ sessions: [Session]) -> [ProgressWeek] {
        var counts: [Millis: Int] = [:]
        for s in sessions { counts[weekStart(s.startedAt), default: 0] += 1 }
        let current = weekStart(nowMs())
        return (0..<12).map { i in
            let start = ProgressText.addWeeks(current, i - 11)
            return ProgressWeek(id: start.date, count: counts[start] ?? 0)
        }
    }
}

enum ProgressText {
    static func addWeeks(_ t: Millis, _ n: Int) -> Millis {
        Calendar.current.date(byAdding: .day, value: 7 * n, to: t.date)?.ms ?? t + Double(n) * 7 * dayMs
    }
    /// Estimates are not precise enough for decimals in lb.
    static func estimate(_ kg: Double, _ unit: WeightUnit) -> Double {
        let v = fromKg(kg, unit)
        return unit == .lb ? v.rounded() : (v * 2).rounded() / 2
    }
    static func shortDay(_ d: Date) -> String { d.formatted(.dateTime.month(.abbreviated).day()) }
    static func longDay(_ d: Date) -> String { d.formatted(.dateTime.month(.abbreviated).day().year()) }

    /// A y range around the values with some air, never starting from zero for no reason.
    static func domain(_ values: [Double]) -> ClosedRange<Double> {
        let low = values.min() ?? 0, high = values.max() ?? 1
        let pad = max((high - low) * 0.15, max(1, high * 0.03))
        return max(0, low - pad)...(high + pad)
    }

    /// One sentence about the direction of a lift.
    static func trend(_ shown: [ProgressPoint], _ unit: WeightUnit, allTime: Bool) -> String {
        guard let a = shown.first, let b = shown.last else { return "No sessions for this lift in this period. Pick a longer one." }
        let u = unit.rawValue
        if shown.count == 1 {
            return "One session \(allTime ? "so far" : "in this period"): about \(numText(estimate(a.kg, unit))) \(u). A second one will show a direction."
        }
        let from = estimate(a.kg, unit), to = estimate(b.kg, unit), diff = to - from
        let span = "from \(longDay(a.date)) to \(longDay(b.date))"
        if abs(diff) < (unit == .lb ? 5 : 2.5) {
            return "About steady \(span): \(numText(from)) \(u) then, \(numText(to)) \(u) at the latest session."
        }
        return "\(diff > 0 ? "Up" : "Down") \(numText(abs(diff))) \(u) \(span), from about \(numText(from)) to \(numText(to)) \(u)."
    }
}

/// Section heading used down the Progress screen.
struct ProgressHeading: View {
    let text: String
    var body: some View {
        Text(text).font(.plate(.headline)).foregroundStyle(Color.primary).textCase(nil)
    }
}
