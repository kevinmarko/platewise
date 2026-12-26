import Foundation

// Muscle recovery: an estimate from logged sets, nothing more.
//
// Every hard set (done, not a warm-up) adds 8 hours before a muscle counts as ready; a set where the
// muscle only helps counts half, as it does for weekly sets. Sets add up: a muscle trained again while
// still recovering starts from what was left. Never more than 4 days past the latest set.

public struct MuscleRecovery: Identifiable, Hashable, Sendable {
    public enum State: Sendable {
        case ready
        /// Ready within a day.
        case soon
        case recovering
    }
    public var muscle: Muscle
    /// The latest hard set that reached this muscle; nil when none is logged.
    public var lastTrained: Millis?
    /// Set credit this muscle got in that workout.
    public var lastSets: Double
    /// Hours until ready; 0 when ready.
    public var hoursLeft: Double

    public var id: Muscle { muscle }
    public var state: State { hoursLeft <= 0 ? .ready : hoursLeft <= Recovery.soonHours ? .soon : .recovering }

    /// "Ready", "Recovering, about 5 hours", "Recovering, about 2 days".
    public var status: String { hoursLeft <= 0 ? "Ready" : "Recovering, \(timeLeft)" }
    var timeLeft: String {
        let hours = Int(hoursLeft.rounded(.up))
        if hours < 22 { return "about \(plural(hours, "hour"))" }
        return "about \(plural(max(1, Int((hoursLeft / 24).rounded())), "day"))"
    }

    /// "Last trained yesterday, 4.5 sets" or "Not trained yet". Days are calendar days.
    public func history(now: Millis, calendar: Calendar = .current) -> String {
        guard let lastTrained else { return "Not trained yet" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: lastTrained.date), to: calendar.startOfDay(for: now.date)).day ?? 0
        let when = switch days {
        case ...0: "today"
        case 1: "yesterday"
        case 2..<14: "\(days) days ago"
        case 14..<60: "\(days / 7) weeks ago"
        default: "\(days / 30) months ago"
        }
        return "Last trained \(when), \(numText(lastSets)) \(lastSets == 1 ? "set" : "sets")"
    }
}

public enum Recovery {
    public static let hoursPerSet = 8.0
    public static let maxHours = 96.0
    public static let soonHours = 24.0
    private static let hourMs: Millis = 3_600_000

    /// One entry per muscle, in the order of `Muscle.allCases`. `active` counts only its logged sets.
    public static func estimate(sessions: [Session], active: Session? = nil, library: [Exercise], now: Millis) -> [MuscleRecovery] {
        let lib = Coach.byId(library)
        var bouts: [Muscle: [(at: Millis, sets: Double)]] = [:]
        for s in sessions + (active.map { [$0] } ?? []) {
            var today: [Muscle: (at: Millis, sets: Double)] = [:]
            for entry in s.exercises {
                let hard = entry.sets.filter(Coach.isHardSet)
                guard !hard.isEmpty, let ex = lib[entry.exerciseId] else { continue }
                // Imported sets may have no time of their own. A clock set wrong must not put a set in the future.
                let at = min(now, hard.map { $0.completedAt ?? s.endedAt ?? s.startedAt }.max() ?? s.startedAt)
                for c in Coach.credit(ex) {
                    let old = today[c.muscle] ?? (at, 0)
                    today[c.muscle] = (max(old.at, at), old.sets + Double(hard.count) * c.credit)
                }
            }
            for (muscle, bout) in today { bouts[muscle, default: []].append(bout) }
        }
        return Muscle.allCases.map { muscle in
            let list = (bouts[muscle] ?? []).sorted { $0.at < $1.at }
            var readyAt: Millis = 0
            for bout in list {
                readyAt = min(max(readyAt, bout.at) + bout.sets * hoursPerSet * hourMs, bout.at + maxHours * hourMs)
            }
            return MuscleRecovery(muscle: muscle, lastTrained: list.last?.at, lastSets: list.last?.sets ?? 0, hoursLeft: max(0, readyAt - now) / hourMs)
        }
    }

    /// Still recovering, next to be ready first.
    public static func recovering(_ all: [MuscleRecovery]) -> [MuscleRecovery] {
        all.filter { $0.state != .ready }.stableSorted { $0.hoursLeft < $1.hoursLeft }
    }
    /// Trained before and ready now, longest rested first.
    public static func rested(_ all: [MuscleRecovery]) -> [MuscleRecovery] {
        all.filter { $0.state == .ready && $0.lastTrained != nil }.stableSorted { ($0.lastTrained ?? 0) < ($1.lastTrained ?? 0) }
    }
    public static func untrained(_ all: [MuscleRecovery]) -> [MuscleRecovery] { all.filter { $0.lastTrained == nil } }

    /// One line about the main muscles, the same ones weekly sets always show.
    public static func readyLine(_ all: [MuscleRecovery]) -> String {
        let main = all.filter { K.majorMuscles.contains($0.muscle) }
        let ready = main.filter { $0.state == .ready }
        if ready.count == main.count { return "Ready to train: all your main muscles." }
        if ready.isEmpty {
            guard let next = recovering(main).first else { return "" }
            return "Your main muscles are still recovering. Next up: \(Coach.words(next.muscle)), \(next.timeLeft)."
        }
        return "Ready to train: \(Coach.list(ready.map { Coach.words($0.muscle) }))."
    }
}

public extension AppModel {
    /// Finished workouts and the logged sets of the one in progress.
    func muscleRecovery(now: Millis = nowMs()) -> [MuscleRecovery] {
        Recovery.estimate(sessions: sessions, active: active, library: library, now: now)
    }
}
