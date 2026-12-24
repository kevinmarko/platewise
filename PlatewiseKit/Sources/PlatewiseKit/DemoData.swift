#if DEBUG
import Foundation

/// Made-up but believable history for screen tests and screenshots. Debug builds only.
public enum DemoData {
    public static let weeks = 10
    public static let upperName = "Upper body"
    public static let lowerName = "Lower body"

    /// (exercise, sets, rep floor, rep ceiling, rest, starting lb, lb added every other week)
    private typealias Lift = (String, Int, Int, Int, Int, Double, Double)
    private static let upper: [Lift] = [
        ("barbell-bench-press", 3, 5, 8, 150, 135, 5), ("barbell-row", 3, 8, 10, 120, 115, 5),
        ("dumbbell-shoulder-press", 3, 8, 12, 90, 35, 2.5), ("lat-pulldown", 3, 10, 12, 90, 100, 5),
    ]
    private static let lower: [Lift] = [
        ("barbell-back-squat", 3, 5, 8, 180, 185, 10), ("barbell-rdl", 3, 8, 10, 120, 155, 10),
        ("leg-press", 3, 10, 15, 90, 230, 10), ("plank", 3, 30, 60, 60, 0, 0),
    ]

    /// Fills an empty model. Three workouts a week, the last one at least a day before `now`.
    @MainActor public static func seed(_ model: AppModel, now: Millis = nowMs()) {
        var p = Profile()
        p.equipment = Equipment.allCases
        p.experience = .intermediate
        p.createdAt = now - Double(weeks * 7 + 3) * dayMs
        // For the pictures of the next training day and of heart rate zones. Reminders stay off: turning them on would ask for permission.
        p.trainingDays = [2, 4, 6]
        p.heartMax = HeartMax(age: 40)

        let routines = [(upperName, upper), (lowerName, lower)].map { name, lifts -> Routine in
            let list = lifts.map { l in RoutineExercise(exerciseId: l.0, sets: l.1, repLo: l.2, repHi: l.3, rir: 2, restSec: l.4) }
            return Routine(name: name, goal: .general, days: [RoutineDay(name: name, exercises: list)], createdAt: p.createdAt, updatedAt: p.createdAt)
        }
        p.activeRoutineId = routines[0].id
        model.saveProfile(p)
        for r in routines.reversed() { model.addRoutine(r) }

        let total = weeks * 3
        for i in 0..<total {
            let back = Double((total - 1 - i) * 7) / 3
            let start = now - (back.rounded(.down) + 1) * dayMs - 2 * 3_600_000
            let routine = routines[i % 2], lifts = i % 2 == 0 ? upper : lower
            // How many times this routine has been done before.
            let time = i / 2
            var clock = start
            let entries = zip(routine.days[0].exercises, lifts).map { re, lift -> SessionExercise in
                let lb = lift.5 + Double(time / 3) * lift.6
                let reps = lift.2 + (time % 3) * ((lift.3 - lift.2) / 2)
                let sets = (0..<lift.1).map { n -> SetLog in
                    clock += Double(lift.4 + 40) * 1000
                    return SetLog(weightKg: toKg(lb, .lb), reps: max(lift.2, reps - (n == lift.1 - 1 ? 1 : 0)), rir: n == lift.1 - 1 ? 1 : 2, done: true, completedAt: clock)
                }
                return SessionExercise(exerciseId: re.exerciseId, target: Target(sets: re.sets, repLo: re.repLo, repHi: re.repHi, rir: re.rir, restSec: re.restSec), sets: sets)
            }
            var session = Session(name: routine.name, routineId: routine.id, dayId: routine.days[0].id, startedAt: start, endedAt: clock + 120_000, exercises: entries)
            // As a Watch would have counted it: most of the time easy, a little of it hard.
            let seconds = Int((clock + 120_000 - start) / 1000)
            let zones = [30, 25, 20, 10, 3].map { seconds * $0 / 100 }
            session.heartZones = HeartZoneTime(max: 180, seconds: zones, below: seconds - zones.reduce(0, +))
            model.restoreFinished(session)
        }
        for w in 0...weeks {
            model.addBodyMetric(toKg(178 + Double(weeks - w) * 0.4, .lb), at: now - Double((weeks - w) * 7) * dayMs - 3_600_000)
        }
        // Every other week, for the pictures of body measurements.
        for w in stride(from: 0, through: weeks, by: 2) {
            let at = now - Double((weeks - w) * 7) * dayMs - 3_600_000
            model.addBodyMeasurement(.waist, (34 - Double(w) * 0.15) * BodyMeasurements.cmPerInch, at: at)
            model.addBodyMeasurement(.upperArm, (13.5 + Double(w) * 0.05) * BodyMeasurements.cmPerInch, at: at)
        }
        // A second place with a short rack of dumbbells. The gym stays the current one.
        if let home = model.addPlace(name: "Home") {
            model.changePlace(home.id) {
                $0.equipment = [.bodyweight, .dumbbell, .bench]
                $0.dumbbellsKg = [10, 15, 20, 25, 30].map { toKg($0, .lb) }
            }
        }
    }
}
#endif
