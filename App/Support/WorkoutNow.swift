import Foundation
import PlatewiseKit

/// The set to do now, in words, for the Lock Screen and the rest alert.
struct WorkoutNow {
    var exercise = "Everything is logged"
    var position = ""
    var count = ""
    var target = ""

    @MainActor init(_ s: Session, model: AppModel) {
        if s.exercises.isEmpty { exercise = s.name; return }
        guard let entry = WorkoutLogic.nextUp(s), let set = WorkoutLogic.currentSet(entry) else { return }
        exercise = model.name(entry.exerciseId)
        position = WorkoutLogic.position(entry, set)
        let warm = set.type == .warmup
        let same = entry.sets.filter { ($0.type == .warmup) == warm }
        count = "\((same.firstIndex { $0.id == set.id } ?? 0) + 1)/\(same.count)"
        target = Self.target(set, model.exercise(entry.exerciseId), model.unit)
    }
    static func target(_ set: SetLog, _ ex: Exercise?, _ unit: WeightUnit) -> String {
        if ex?.isCardio == true { return Cardio.targetText(set.reps, set.reps) }
        let timed = ex?.measure == .seconds
        guard set.weightKg > 0 else { return timed ? plural(set.reps, "second") : plural(set.reps, "rep") }
        let weight = (ex?.loading == .bodyweight ? "+" : "") + weightText(set.weightKg, unit)
        return "\(weight) × \(set.reps)\(timed ? " s" : "")"
    }
    var sentence: String { [exercise, position, target].filter { !$0.isEmpty }.joined(separator: ", ") }
}
