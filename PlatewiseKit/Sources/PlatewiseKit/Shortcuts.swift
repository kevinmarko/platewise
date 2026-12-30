import Foundation

/// What Siri and Shortcuts do, and what they say back. The App Intents only call these.
public struct ShortcutReply: Equatable, Sendable {
    public var text: String
    /// Show the workout screen.
    public var openWorkout: Bool
    public init(_ text: String, openWorkout: Bool = false) { self.text = text; self.openWorkout = openWorkout }
}

/// One workout of one routine, as Siri and Shortcuts list it.
public struct ShortcutWorkout: Hashable, Identifiable, Sendable {
    public var id: String
    public var routineId: String, dayId: String
    public var title: String
    public var routineName: String
}

/// What the workout screen shows that the saved workout does not hold: the exercise and set picked by hand, and the numbers typed for sets not logged yet.
public struct ShortcutShown: Sendable {
    public struct Typed: Sendable {
        public var weightKg: Double?
        public var reps: Int?
        /// nil = untouched, .some(nil) = cleared.
        public var rir: Int??
        /// Cardio. nil = untouched, 0 = cleared.
        public var distanceM: Double?
        public init(weightKg: Double? = nil, reps: Int? = nil, rir: Int?? = nil, distanceM: Double? = nil) {
            self.weightKg = weightKg; self.reps = reps; self.rir = rir; self.distanceM = distanceM
        }
    }
    public var entryId: String?, setId: String?
    /// By set id.
    public var typed: [String: Typed]
    public init(entryId: String? = nil, setId: String? = nil, typed: [String: Typed] = [:]) {
        self.entryId = entryId; self.setId = setId; self.typed = typed
    }
}

public extension AppModel {
    var shortcutWorkouts: [ShortcutWorkout] {
        routines.flatMap { r in r.days.map { d in ShortcutWorkout(id: "\(r.id)|\(d.id)", routineId: r.id, dayId: d.id, title: r.title(of: d), routineName: r.name) } }
    }
    /// Matches a spoken or typed name against workout and routine names.
    func shortcutWorkouts(matching text: String) -> [ShortcutWorkout] {
        let words = ExerciseSearch.fold(text).split(separator: " ")
        return shortcutWorkouts.filter { w in
            let hay = ExerciseSearch.fold("\(w.routineName) \(w.title)")
            return words.allSatisfy { hay.contains($0) }
        }
    }

    // MARK: Starting
    func startNextFromShortcut() -> ShortcutReply {
        if let early = beforeStarting() { return early }
        if todayRoutineHeld { return ShortcutReply(Self.referText) }
        guard let r = todayRoutine else {
            return ShortcutReply(routines.isEmpty ? "You have no routine yet. Make one in Platewise first." : "Pick a routine for Today in Platewise first.")
        }
        guard let d = RoutineLogic.nextDay(r, sessions: sessions) else { return ShortcutReply("\(r.name) has no workouts yet.") }
        return start(r, d)
    }
    func startFromShortcut(_ id: String) -> ShortcutReply {
        guard let w = shortcutWorkouts.first(where: { $0.id == id }), let r = routine(w.routineId), let d = r.days.first(where: { $0.id == w.dayId }) else {
            if let early = beforeStarting() { return early }
            return ShortcutReply("That workout is no longer in your routines.")
        }
        if let active, active.dayId != d.id { return ShortcutReply("\(active.name) is already in progress. Finish it before starting another.", openWorkout: true) }
        return beforeStarting() ?? start(r, d)
    }
    private func beforeStarting() -> ShortcutReply? {
        if profile == nil { return ShortcutReply("Open Platewise and finish setting up first.") }
        if let active { return ShortcutReply("\(active.name) is already in progress.", openWorkout: true) }
        return nil
    }
    private func start(_ r: Routine, _ d: RoutineDay) -> ShortcutReply {
        if d.exercises.isEmpty { return ShortcutReply("\(r.title(of: d)) has no exercises yet. Add some in Platewise first.") }
        do {
            let s = try startWorkout(routineId: r.id, dayId: d.id)
            return ShortcutReply("Started \(s.name). \(nextText())", openWorkout: true)
        } catch WorkoutError.screeningRefer {
            return ShortcutReply(Self.referText)
        } catch {
            return ShortcutReply("Could not start the workout. Try again in Platewise.")
        }
    }
    static var referText: String { "Check with a clinician first. Then update your health answers in settings to use ready-made routines." }

    // MARK: During a workout
    /// Logs the current set with the weight and reps it shows.
    /// `onScreen` is what the workout screen has picked and typed; without it the plan's next set is logged as planned.
    func logCurrentSetFromShortcut(onScreen: ShortcutShown? = nil) -> ShortcutReply {
        guard let s = active else { return ShortcutReply("No workout is in progress.") }
        if s.exercises.isEmpty { return ShortcutReply("Your workout has no exercises yet.") }
        // The exercise picked by hand, while it still has a set to log. A picked set that is already logged is not logged again.
        var picked: (SessionExercise, SetLog)?
        if let e = s.exercises.first(where: { $0.id == onScreen?.entryId }),
           let x = e.sets.first(where: { $0.id == onScreen?.setId && !$0.done }) ?? WorkoutLogic.currentSet(e) { picked = (e, x) }
        if picked == nil, let e = WorkoutLogic.nextUp(s), let x = WorkoutLogic.currentSet(e) { picked = (e, x) }
        guard let picked else { return ShortcutReply("Every set is already logged. Open Platewise to finish.") }
        let entry = picked.0
        var set = picked.1
        let typed = onScreen?.typed[set.id], cardio = exercise(entry.exerciseId)?.isCardio == true
        if let kg = typed?.weightKg, kg >= 0, !cardio { set.weightKg = kg }
        if let n = typed?.reps, n > 0 { set.reps = n }
        if let r = typed?.rir { set.rir = r }
        if let d = typed?.distanceM { set.distanceM = d > 0 ? d : nil }
        if let w = stopwatch(for: set.id), w.isRunning || (typed?.reps ?? 0) <= 0 { set.reps = max(1, w.seconds()) }
        let what = "\(name(entry.exerciseId)), \(spoken(set, entry.exerciseId))"
        guard let done = logSet(entry.id, set.id, weightKg: set.weightKg, reps: set.reps, rir: set.type == .warmup ? nil : set.rir, distanceM: set.distanceM) else { return ShortcutReply("That set is already logged.") }
        if let problem = saveError { return ShortcutReply(problem) }
        let rest = done.rest > 0 ? " Rest \(plural(done.rest, "second"))." : ""
        return ShortcutReply("Logged \(what).\(rest) \(nextText())")
    }
    func skipRestFromShortcut() -> ShortcutReply {
        guard active != nil, let r = rest, !r.isOver() else { return ShortcutReply("No rest timer is running.") }
        skipRest()
        return ShortcutReply("Rest skipped. \(nextText())")
    }
    func addRestFromShortcut(_ seconds: Int) -> ShortcutReply {
        guard active != nil, rest != nil else { return ShortcutReply("No rest timer is running.") }
        let s = min(600, max(5, seconds))
        addRest(s)
        return ShortcutReply("Added \(plural(s, "second")). \(plural(Int((rest?.left() ?? 0).rounded()), "second")) of rest left.")
    }
    func weekFromShortcut(now: Date = Date(), calendar: Calendar = .current) -> ShortcutReply {
        guard profile != nil else { return ShortcutReply("Open Platewise and finish setting up first.") }
        let snap = widgetSnapshot(), week = snap.week(at: now, calendar: calendar)
        var text = "You've done \(week.done) of \(plural(snap.weeklyGoal, "workout")) this week."
        if let a = snap.active { text += " \(a.name) is in progress." }
        else if let n = snap.next { text += " Next is \(n.title), about \(plural(n.minutes, "minute"))." }
        return ShortcutReply(text)
    }

    private func nextText() -> String {
        guard let s = active, let entry = WorkoutLogic.nextUp(s), let set = WorkoutLogic.currentSet(entry) else { return "That was the last set. Open Platewise to finish." }
        return "Next: \(name(entry.exerciseId)), \(WorkoutLogic.position(entry, set).lowercased()), \(spoken(set, entry.exerciseId))."
    }
    private func spoken(_ set: SetLog, _ exerciseId: String) -> String {
        let ex = exercise(exerciseId)
        if ex?.isCardio == true { return Cardio.spoken(seconds: set.reps, meters: set.distanceM, ex, unit) }
        let amount = plural(set.reps, ex?.measure == .seconds ? "second" : "rep")
        guard set.weightKg > 0 else { return amount }
        return "\(ex?.loading == .bodyweight ? "plus " : "")\(weightText(set.weightKg, unit)) for \(amount)"
    }
}
