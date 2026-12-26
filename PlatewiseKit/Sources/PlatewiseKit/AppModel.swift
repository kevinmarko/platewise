import Foundation
import Observation

/// Wall-clock based, so it survives locking the phone and relaunching.
public struct RestState: Codable, Hashable, Sendable {
    public var endsAt: Millis
    /// Full length in seconds, for drawing progress.
    public var total: Int
    public func left(at now: Millis = nowMs()) -> Double { max(0, (endsAt - now) / 1000) }
    public func isOver(at now: Millis = nowMs()) -> Bool { now >= endsAt }
}
/// Everything needed to undo one logged set.
public struct LoggedSet: Hashable, Sendable {
    public var exerciseEntryId: String, setId: String, rest: Int
    var was: SetLog
    var carried: [String: Double]
    /// The weight that was carried to them.
    var weightKg: Double
    /// Which logging this undoes. The other device may have undone it and logged the set again.
    var at: Millis
}
public enum WorkoutError: Error, Equatable { case notFound, noProfile, screeningRefer }

/// The whole app state. Every change is saved to disk before the method returns. Used by both the iPhone and the Watch app.
@MainActor @Observable
public final class AppModel {
    /// nil until setup is finished.
    public private(set) var profile: Profile?
    /// Most recently changed first.
    public private(set) var routines: [Routine] = []
    /// Finished workouts, newest first.
    public private(set) var sessions: [Session] = []
    /// The workout in progress.
    public private(set) var active: Session?
    public private(set) var rest: RestState?
    /// Runs while a cardio set is being done. See Cardio.
    public private(set) var stopwatch: CardioStopwatch?
    public private(set) var customExercises: [Exercise] = []
    /// Oldest first.
    public private(set) var bodyMetrics: [BodyMetric] = []
    /// Oldest first. Changed in Measurements.swift.
    public internal(set) var bodyMeasurements: [BodyMeasurement] = []
    /// Built-in and custom exercises, by name.
    public private(set) var library: [Exercise] = []
    /// Set when something could not be written; show it.
    public var saveError: String?
    @ObservationIgnored private var byId: [String: Exercise] = [:]
    @ObservationIgnored let storage: Storage
    @ObservationIgnored private let source: String?

    // Hooks for the platform layers (Live Activity, notifications, Health, Watch).
    @ObservationIgnored public var onWorkoutChange: ((_ active: Session?, _ rest: RestState?) -> Void)?
    @ObservationIgnored public var onFinish: ((Session) -> Void)?
    /// Profile, routines, custom exercises or history changed.
    @ObservationIgnored public var onDataChange: (() -> Void)?
    /// Everything was deleted. Called before the other hooks.
    @ObservationIgnored public var onWipe: (() -> Void)?

    /// Watch only: the time in heart rate zones of a workout that is over. Set by HeartZoneRecorder.
    @ObservationIgnored var heartZones: ((Session) -> HeartZoneTime?)?

    /// source is "watch" on the Watch and nil on the iPhone.
    public init(storage: Storage = .standard(), source: String? = nil) {
        self.storage = storage; self.source = source
        profile = storage.load(Profile.self, from: storage.url("profile"))
        routines = (storage.load([Routine].self, from: storage.url("routines")) ?? []).sorted { $0.updatedAt > $1.updatedAt }
        customExercises = storage.load([Exercise].self, from: storage.url("exercises")) ?? []
        bodyMetrics = (storage.load([BodyMetric].self, from: storage.url("body")) ?? []).sorted { $0.at < $1.at }
        bodyMeasurements = (storage.load([BodyMeasurement].self, from: storage.url("measurements")) ?? []).sorted { $0.at < $1.at }
        let all = storage.loadSessions().sorted { $0.startedAt > $1.startedAt }
        sessions = all.filter { $0.endedAt != nil }
        active = all.first { $0.endedAt == nil }
        if active != nil, let r = storage.load(RestState.self, from: storage.url("rest")), nowMs() - r.endsAt < 15 * 60_000 { rest = r }
        if active != nil { stopwatch = storage.load(CardioStopwatch.self, from: storage.url("stopwatch")) }
        rebuildLibrary()
    }

    // MARK: Lookups
    public func exercise(_ id: String) -> Exercise? { byId[id] }
    public func name(_ id: String) -> String { byId[id]?.name ?? "Removed exercise" }
    public func routine(_ id: String?) -> Routine? { id.flatMap { id in routines.first { $0.id == id } } }
    public func session(_ id: String) -> Session? { sessions.first { $0.id == id } }
    public var unit: WeightUnit { profile?.unit ?? .lb }
    public var screening: ScreeningResult? { profile.map { Coach.assessScreening($0.screening) } }
    /// The routine for Today. A ready-made one is held back while the health answers say to see a clinician.
    public var todayRoutine: Routine? { routine(profile?.activeRoutineId).flatMap { $0.coachId != nil && screening?.status == .refer ? nil : $0 } }
    /// What the app would suggest now; nil when it may not suggest.
    public func prescription(_ re: RoutineExercise) -> Prescription? {
        guard let p = profile, let ex = byId[re.exerciseId], screening?.status != .refer else { return nil }
        return Coach.prescribe(re, exercise: ex, sessions: sessions, profile: p, now: nowMs())
    }
    /// What the routine’s weight box shows: the weight typed there, else the one that would be suggested.
    public func routineWeight(_ re: RoutineExercise) -> Double? { Coach.typedWeight(re, sessions: sessions) ?? prescription(re)?.weightKg }
    public func previousSet(_ ex: SessionExercise, _ set: SetLog) -> SetLog? { WorkoutLogic.previousSet(sessions, ex, set) }
    public func totals(_ s: Session) -> (sets: Int, volumeKg: Double) { WorkoutLogic.totals(s) { self.byId[$0] } }
    public func findExercises(_ query: String, muscle: Muscle? = nil, ownedOnly: Bool = true, cardioOnly: Bool = false) -> [Exercise] {
        ExerciseSearch.find(query, in: library, muscle: muscle, owned: ownedOnly ? profile?.equipment : nil, cardioOnly: cardioOnly)
    }
    /// Up to eight, most recent first.
    public var recentExercises: [Exercise] {
        var seen = Set<String>(), out: [Exercise] = []
        for s in (active.map { [$0] } ?? []) + sessions.prefix(20) { for e in s.exercises where out.count < 8 && seen.insert(e.exerciseId).inserted { if let x = byId[e.exerciseId] { out.append(x) } } }
        return out
    }
    public var deloadAdvice: DeloadAdvice? {
        guard let p = profile, p.deloads, screening?.status != .refer, (p.deloadUntil ?? 0) <= nowMs(), nowMs() - (p.deloadSnoozedAt ?? 0) > 7 * dayMs else { return nil }
        let a = Coach.checkDeload(sessions: sessions, library: library, profile: p, now: nowMs())
        return a.due ? a : nil
    }

    // MARK: Profile
    public func saveProfile(_ p: Profile) { profile = p; write(p, "profile"); onDataChange?() }
    public func updateProfile(_ change: (inout Profile) -> Void) { guard var p = profile else { return }; change(&p); saveProfile(p) }

    // MARK: Routines
    @discardableResult public func createRoutine(name: String? = nil) -> Routine {
        let taken = Set(routines.map(\.name)); var n = name ?? "My routine", i = 2
        if name == nil { while taken.contains(n) { n = "My routine \(i)"; i += 1 } }
        let r = Routine(name: n, goal: profile?.goal ?? .general, days: [RoutineDay(name: n)])
        addRoutine(r); return r
    }
    /// Saves a new routine and shows it on Today if nothing is there, or always with `show`.
    public func addRoutine(_ r: Routine, show: Bool = false) {
        routines.insert(r, at: 0); writeRoutines()
        if show || routine(profile?.activeRoutineId) == nil { updateProfile { $0.activeRoutineId = r.id } }
    }
    public func updateRoutine(_ id: String, _ change: (inout Routine) -> Void) {
        guard let i = routines.firstIndex(where: { $0.id == id }) else { return }
        change(&routines[i])
        for d in routines[i].days.indices { RoutineLogic.tidySupersets(&routines[i].days[d].exercises) }
        routines[i].updatedAt = nowMs(); writeRoutines()
    }
    /// Returns the deleted routine; pass it to addRoutine(show:) to undo.
    @discardableResult public func deleteRoutine(_ id: String) -> Routine? {
        guard let i = routines.firstIndex(where: { $0.id == id }) else { return nil }
        let r = routines.remove(at: i); writeRoutines()
        if profile?.activeRoutineId == id { updateProfile { $0.activeRoutineId = routines.first?.id } }
        return r
    }
    @discardableResult public func duplicateRoutine(_ id: String) -> Routine? {
        guard var r = routine(id) else { return nil }
        r.id = uid(); r.name += " copy"; r.days = r.days.map { RoutineLogic.copyDay($0) }; r.createdAt = nowMs(); r.updatedAt = nowMs()
        routines.insert(r, at: 0); writeRoutines(); return r
    }
    public func addExercises(_ list: [Exercise], routineId: String, dayId: String) {
        updateRoutine(routineId) { r in if let d = r.days.firstIndex(where: { $0.id == dayId }) { r.days[d].exercises += list.map(RoutineLogic.newExercise) } }
    }
    /// Adds an exercise whose sets, reps and weight were already chosen.
    public func addEntry(_ entry: RoutineExercise, routineId: String, dayId: String) {
        updateRoutine(routineId) { r in if let d = r.days.firstIndex(where: { $0.id == dayId }) { r.days[d].exercises.append(entry) } }
    }
    public func addWorkout(routineId: String) {
        updateRoutine(routineId) { r in
            if r.days.count == 1 && r.days[0].name == r.name { r.days[0].name = "Workout 1" }
            r.days.append(RoutineDay(name: "Workout \(r.days.count + 1)"))
        }
    }

    // MARK: Exercises
    public func saveCustomExercise(_ e: Exercise) {
        var x = e; x.custom = true
        if let i = customExercises.firstIndex(where: { $0.id == x.id }) { customExercises[i] = x } else { customExercises.append(x) }
        write(customExercises, "exercises"); rebuildLibrary(); onDataChange?()
    }
    public func isUsed(_ exerciseId: String) -> Bool {
        routines.contains { $0.days.contains { $0.exercises.contains { $0.exerciseId == exerciseId } } } || ((active.map { [$0] } ?? []) + sessions).contains { $0.exercises.contains { $0.exerciseId == exerciseId } }
    }
    /// False when it is still used somewhere.
    @discardableResult public func deleteCustomExercise(_ id: String) -> Bool {
        guard !isUsed(id) else { return false }
        customExercises.removeAll { $0.id == id }; write(customExercises, "exercises"); rebuildLibrary(); onDataChange?(); return true
    }

    // MARK: Starting and ending a workout
    /// Returns the workout in progress if there is one.
    @discardableResult public func startWorkout(routineId: String, dayId: String) throws -> Session {
        if let active { return active }
        guard let p = profile else { throw WorkoutError.noProfile }
        guard let r = routine(routineId), let day = r.days.first(where: { $0.id == dayId }) else { throw WorkoutError.notFound }
        if r.coachId != nil && screening?.status == .refer { throw WorkoutError.screeningRefer }
        let now = nowMs()
        return begin(Session(name: r.title(of: day), routineId: r.id, dayId: day.id, startedAt: now, exercises: day.exercises.map { WorkoutLogic.build($0, exercise: byId[$0.exerciseId], sessions: sessions, profile: p, now: now) }))
    }
    @discardableResult public func startEmpty(name: String = "Workout") -> Session { active ?? begin(Session(name: name)) }
    @discardableResult public func repeatSession(_ id: String) throws -> Session {
        if let active { return active }
        guard let p = profile else { throw WorkoutError.noProfile }
        guard let old = session(id) else { throw WorkoutError.notFound }
        if screening?.status == .refer && old.exercises.contains(where: { $0.prescription != nil }) { throw WorkoutError.screeningRefer }
        let now = nowMs()
        let list = old.exercises.enumerated().compactMap { i, e -> SessionExercise? in
            // A swap part way left two entries that share one set count.
            // Looked for anywhere: the replacement may have been moved later.
            let split = old.exercises.enumerated().contains { $0.offset != i && $0.element.substitutedFrom == e.exerciseId }
            let ex = byId[e.exerciseId], reps = e.sets.filter { $0.type != .warmup && (!split || $0.done) }.map(\.reps)
            // Swapped away before a single set: only the replacement is repeated.
            if split && reps.isEmpty { return nil }
            var t = e.target ?? WorkoutLogic.defaultTarget(ex, p)
            if e.target == nil, let lo = reps.min(), let hi = reps.max() { t.sets = reps.count; t.repLo = lo; t.repHi = hi }
            if split { t.sets = reps.count }
            return WorkoutLogic.build(RoutineExercise(exerciseId: e.exerciseId, sets: t.sets, repLo: t.repLo, repHi: t.repHi, rir: t.rir, restSec: t.restSec, supersetGroup: t.supersetGroup), exercise: ex, sessions: sessions, profile: p, now: now)
        }
        return begin(Session(name: old.name, routineId: old.routineId, dayId: old.dayId, startedAt: now, exercises: list))
    }
    private func begin(_ s: Session) -> Session {
        var s = s; s.source = source
        if let u = profile?.deloadUntil, u > nowMs() { s.isDeload = true }
        active = s; setRest(nil); writeActive(); return s
    }
    public func discardWorkout() {
        guard let s = active else { return }
        active = nil; setRest(nil); setStopwatch(nil); storage.remove(storage.sessionURL(s.id)); onWorkoutChange?(nil, nil)
    }
    /// Sets that would be dropped by finishing now.
    public var unloggedSets: Int { active?.exercises.flatMap(\.sets).filter { !$0.done && $0.pain != true }.count ?? 0 }
    public var loggedSets: Int { active?.exercises.flatMap(\.sets).filter(\.done).count ?? 0 }
    /// Drops unlogged sets (a pain flag is kept), saves, and returns the finished workout with its notes.
    @discardableResult public func finishWorkout(fatigue: Int? = nil, note: String = "") -> Session? {
        guard var s = active, let p = profile else { return nil }
        s.exercises = s.exercises.compactMap { e in var e = e; e.sets = e.sets.filter { $0.done || $0.pain == true }; return e.sets.isEmpty ? nil : e }
        let now = nowMs()
        s.endedAt = max(now, s.startedAt); s.fatigue = fatigue
        let text = note.trimmingCharacters(in: .whitespacesAndNewlines); s.note = text.isEmpty ? nil : text
        s.heartZones = heartZones?(s)
        s.review = Coach.reviewSession(s, previous: sessions, library: library, profile: p, now: now)
        active = nil; setRest(nil); setStopwatch(nil); insert(s)
        onWorkoutChange?(nil, nil); onFinish?(s); onDataChange?()
        return s
    }

    // MARK: Logging
    // Every change here also reaches the other device: LiveLink compares the workout before and after, so nothing has to be reported by hand.
    /// Completes one set and starts the rest timer. A changed weight moves on to the remaining sets of the same type. nil if already logged.
    @discardableResult public func logSet(_ entryId: String, _ setId: String, weightKg: Double, reps: Int, rir: Int? = nil, distanceM: Double? = nil) -> LoggedSet? {
        guard var s = active, let e = s.exercises.firstIndex(where: { $0.id == entryId }), let i = s.exercises[e].sets.firstIndex(where: { $0.id == setId }), !s.exercises[e].sets[i].done else { return nil }
        let was = s.exercises[e].sets[i]; var carried: [String: Double] = [:]
        if was.type != .warmup && weightKg != was.weightKg {
            for k in s.exercises[e].sets.indices where k != i && !s.exercises[e].sets[k].done && s.exercises[e].sets[k].type == was.type {
                carried[s.exercises[e].sets[k].id] = s.exercises[e].sets[k].weightKg; s.exercises[e].sets[k].weightKg = weightKg
            }
        }
        // Always later than the set before, even if the clock was set back, because the order decides what comes next.
        let latest = s.exercises.flatMap(\.sets).compactMap(\.completedAt).max() ?? 0
        s.exercises[e].sets[i].weightKg = weightKg; s.exercises[e].sets[i].reps = reps; s.exercises[e].sets[i].rir = rir; s.exercises[e].sets[i].distanceM = Cardio.clean(distanceM)
        s.exercises[e].sets[i].done = true; s.exercises[e].sets[i].completedAt = max(nowMs(), latest + 1)
        let secs = WorkoutLogic.restAfter(s, s.exercises[e], s.exercises[e].sets[i])
        active = s; setRest(secs > 0 ? RestState(endsAt: nowMs() + Double(secs) * 1000, total: secs) : nil); writeActive()
        return LoggedSet(exerciseEntryId: entryId, setId: setId, rest: secs, was: was, carried: carried, weightKg: weightKg, at: s.exercises[e].sets[i].completedAt ?? 0)
    }
    /// False when that logging is already gone, for example undone on the other device.
    @discardableResult public func undo(_ l: LoggedSet) -> Bool {
        guard let now = active?.exercises.first(where: { $0.id == l.exerciseEntryId })?.sets.first(where: { $0.id == l.setId }), now.done, now.completedAt == l.at else { return false }
        change(l.exerciseEntryId) { e in
            for k in e.sets.indices {
                if e.sets[k].id == l.setId { let now = e.sets[k]; e.sets[k] = l.was; e.sets[k].pain = now.pain; e.sets[k].type = now.type }
                // A weight changed since it was carried over is left alone.
                else if let kg = l.carried[e.sets[k].id], !e.sets[k].done, e.sets[k].weightKg == l.weightKg { e.sets[k].weightKg = kg }
            }
        }
        setRest(nil); onWorkoutChange?(active, rest)
        return true
    }
    /// Marks a logged set as not done and stops the rest timer. Its numbers stay.
    public func unlogSet(_ entryId: String, _ setId: String) {
        guard active?.exercises.first(where: { $0.id == entryId })?.sets.contains(where: { $0.id == setId && $0.done }) == true else { return }
        setRest(nil)
        change(entryId) { e in if let i = e.sets.firstIndex(where: { $0.id == setId }) { e.sets[i].done = false; e.sets[i].completedAt = nil } }
    }
    /// Edits any set, logged or not.
    public func updateSet(_ entryId: String, _ setId: String, _ edit: (inout SetLog) -> Void) { change(entryId) { e in if let i = e.sets.firstIndex(where: { $0.id == setId }) { edit(&e.sets[i]) } } }
    public func addSet(_ entryId: String) {
        change(entryId) { e in
            let like = e.sets.last { $0.type != .warmup } ?? e.sets.last
            e.sets.append(SetLog(type: like.map { $0.type == .warmup ? .working : $0.type } ?? .working, weightKg: like?.weightKg ?? 0, reps: like?.reps ?? e.target?.repLo ?? 8))
        }
    }
    /// The next suggested warm-up, else half the working weight.
    public func addWarmup(_ entryId: String) {
        guard let p = profile, let entry = active?.exercises.first(where: { $0.id == entryId }), let ex = byId[entry.exerciseId], !ex.isCardio else { return }
        let kg = entry.sets.first { $0.type != .warmup }?.weightKg ?? entry.sets.last?.weightKg ?? 0, warm = entry.sets.filter { $0.type == .warmup }.count
        let list = kg > 0 ? Coach.warmupSets(workingKg: kg, exercise: ex, profile: p) : []
        // Easier means less weight, except on an assisted machine, where it means more help.
        let easier = Coach.isAssisted(ex) && kg > 0 ? max(Coach.snapLoad(kg * 1.25, ex, p), Coach.nextUp(kg, ex, p))
            : Coach.fitLoad(max(Coach.barFor(ex, p), snapKg(kg / 2, p.unit, step: weightStep(p.unit, ex), mode: .down)), ex, p)
        let w = warm < list.count ? list[warm] : WarmupSet(weightKg: easier, reps: ex.measure == .seconds ? 20 : 8)
        change(entryId) { $0.sets.insert(SetLog(type: .warmup, weightKg: w.weightKg, reps: w.reps), at: min(warm, $0.sets.count)) }
    }
    /// Returns the removed set and its place, for undo.
    @discardableResult public func removeSet(_ entryId: String, _ setId: String) -> (set: SetLog, index: Int)? {
        var out: (SetLog, Int)?
        change(entryId) { e in if let i = e.sets.firstIndex(where: { $0.id == setId }) { out = (e.sets.remove(at: i), i) } }
        return out
    }
    public func restoreSet(_ entryId: String, _ set: SetLog, at index: Int) { change(entryId) { e in if !e.sets.contains(where: { $0.id == set.id }) { e.sets.insert(set, at: min(index, e.sets.count)) } } }
    public func setNote(_ entryId: String, _ note: String) { change(entryId) { $0.note = note.isEmpty ? nil : note } }
    @discardableResult public func addToWorkout(_ list: [Exercise]) -> [String] {
        guard var s = active, let p = profile else { return [] }
        let new = list.map { ex -> SessionExercise in
            let t = WorkoutLogic.defaultTarget(ex, p)
            return WorkoutLogic.build(RoutineExercise(exerciseId: ex.id, sets: t.sets, repLo: t.repLo, repHi: t.repHi, rir: t.rir, restSec: t.restSec), exercise: ex, sessions: sessions, profile: p, now: nowMs())
        }
        s.exercises += new; active = s; writeActive(); return new.map(\.id)
    }
    /// Logged sets stay under the old exercise and the new one takes the rest. Returns the entry to show next.
    @discardableResult public func swapExercise(_ entryId: String, for ex: Exercise) -> String {
        guard var s = active, let p = profile, let i = s.exercises.firstIndex(where: { $0.id == entryId }), s.exercises[i].exerciseId != ex.id else { return entryId }
        let old = s.exercises[i], done = old.sets.filter(\.done)
        var t = old.target ?? WorkoutLogic.defaultTarget(ex, p)
        // A rep range, a hold range and minutes of cardio are not interchangeable. Three sets of lifting are not three runs either.
        if let was = byId[old.exerciseId], was.isCardio != ex.isCardio { let g = t.supersetGroup; t = WorkoutLogic.defaultTarget(ex, p); t.supersetGroup = g }
        else if let was = byId[old.exerciseId], was.measure != ex.measure { var d = WorkoutLogic.defaultTarget(ex, p); d.sets = t.sets; d.supersetGroup = t.supersetGroup; t = d }
        let hard = byId[old.exerciseId].map { $0.isCardio != ex.isCardio } == true ? 0 : done.filter { $0.type != .warmup }.count
        var next = WorkoutLogic.build(RoutineExercise(exerciseId: ex.id, sets: t.sets, repLo: t.repLo, repHi: t.repHi, rir: t.rir, restSec: t.restSec, supersetGroup: t.supersetGroup), exercise: ex, sessions: sessions, profile: p, now: nowMs(), warmups: done.isEmpty, count: done.isEmpty ? nil : max(1, t.sets - hard))
        // A split exercise asks only for what is left, so history does not read it as cut short.
        if !done.isEmpty {
            let left = max(1, t.sets - hard)
            next.target?.sets = left
            if let reps = next.prescription?.reps, reps.count > left { next.prescription?.reps = Array(reps.prefix(left)) }
        }
        // A pain flag stays with the exercise that hurt, logged or not.
        let stays = old.sets.filter { $0.done || $0.pain == true }
        // Replaced before anything was logged, the one in between never happened: the swap is from the one before it.
        let from = stays.isEmpty ? old.substitutedFrom ?? old.exerciseId : old.exerciseId
        // Straight back to the original, with no part of it kept, is no swap at all.
        next.substitutedFrom = from == ex.id && !s.exercises.contains { $0.id != old.id && $0.exerciseId == from } ? nil : from
        if stays.isEmpty { s.exercises[i] = next } else { s.exercises[i].sets = stays; s.exercises.insert(next, at: i + 1) }
        active = s; writeActive(); return next.id
    }
    public func removeFromWorkout(_ entryId: String) { guard var s = active else { return }; s.exercises.removeAll { $0.id == entryId }; active = s; writeActive() }
    public func moveInWorkout(from: IndexSet, to: Int) { guard var s = active else { return }; s.exercises = moved(s.exercises, from: from, to: to); active = s; writeActive() }

    // MARK: Rest
    public func skipRest() { setRest(nil); onWorkoutChange?(active, rest) }
    public func addRest(_ seconds: Int) {
        guard var r = rest else { return }
        let now = nowMs(); if r.isOver(at: now) && seconds < 0 { return }
        r.endsAt = (r.isOver(at: now) ? now : r.endsAt) + Double(seconds) * 1000; r.total = max(1, r.total + seconds)
        setRest(r.isOver(at: now) ? nil : r); onWorkoutChange?(active, rest)
    }

    // MARK: History
    public func updateFinished(_ id: String, _ edit: (inout Session) -> Void) {
        guard let i = sessions.firstIndex(where: { $0.id == id }) else { return }
        var s = sessions[i]; edit(&s); if let e = s.endedAt, e < s.startedAt { s.endedAt = s.startedAt }
        sessions.remove(at: i); insert(s); onDataChange?()
    }
    /// Rebuilds the notes after an edit.
    public func refreshReview(_ id: String) {
        guard let p = profile, let s = session(id) else { return }
        let before = sessions.filter { $0.startedAt < s.startedAt }
        updateFinished(id) { $0.review = Coach.reviewSession(s, previous: before, library: library, profile: p, now: s.endedAt ?? nowMs()) }
    }
    @discardableResult public func deleteFinished(_ id: String) -> Session? {
        guard let i = sessions.firstIndex(where: { $0.id == id }) else { return nil }
        let s = sessions.remove(at: i); storage.remove(storage.sessionURL(id)); onDataChange?(); return s
    }
    public func restoreFinished(_ s: Session) { guard session(s.id) == nil else { return }; insert(s); onDataChange?() }
    public func addBodyMetric(_ kg: Double, at: Millis = nowMs()) { bodyMetrics.append(BodyMetric(at: at, weightKg: kg)); bodyMetrics.sort { $0.at < $1.at }; write(bodyMetrics, "body") }
    public func deleteBodyMetric(_ id: String) { bodyMetrics.removeAll { $0.id == id }; write(bodyMetrics, "body") }

    // MARK: Backup
    /// The file opens in the web app too.
    public func exportBackup() throws -> Data {
        try JSONEncoder().encode(BackupFile(app: "platewise", version: 1, exportedAt: nowMs(), data: .init(profile: profile.map { [$0] } ?? [], routines: routines, sessions: (active.map { [$0] } ?? []) + sessions, customExercises: customExercises, bodyMetrics: bodyMetrics, bodyMeasurements: bodyMeasurements.isEmpty ? nil : bodyMeasurements)))
    }
    /// Replaces everything, or throws BackupProblem and changes nothing. Returns a sentence to show.
    @discardableResult public func importBackup(_ data: Data) throws -> String {
        struct Head: Decodable { var app: String?; var version: Int? }
        guard let head = try? JSONDecoder().decode(Head.self, from: data) else { throw BackupProblem(message: "This file is not a readable backup. Nothing was changed.") }
        guard head.app == "platewise" else { throw BackupProblem(message: "This is not a Platewise backup. Nothing was changed.") }
        guard head.version == 1 else { throw BackupProblem(message: "This backup comes from a different version of Platewise. Nothing was changed.") }
        guard let f = try? JSONDecoder().decode(BackupFile.self, from: data).data else { throw BackupProblem(message: "This backup is damaged. Nothing was changed.") }
        guard let p = f.profile.first else { throw BackupProblem(message: "This backup has no settings in it. Nothing was changed.") }
        let open = f.sessions.filter { $0.endedAt == nil }
        guard open.count <= 1, Set(f.sessions.map(\.id)).count == f.sessions.count, Set(f.routines.map(\.id)).count == f.routines.count else { throw BackupProblem(message: "This backup is damaged. Nothing was changed.") }
        let old = (active.map { [$0] } ?? []) + sessions
        let keep = Set(f.sessions.map(\.id))
        let newRoutines = f.routines.sorted { $0.updatedAt > $1.updatedAt }, newBody = f.bodyMetrics.sorted { $0.at < $1.at }
        let newMeasurements = (f.bodyMeasurements ?? []).sorted { $0.at < $1.at }
        // Everything is written before anything old is deleted, so a full disk leaves the old data whole.
        do {
            for s in f.sessions { try storage.save(s, to: storage.sessionURL(s.id)) }
            try storage.save(p, to: storage.url("profile")); try storage.save(newRoutines, to: storage.url("routines"))
            try storage.save(f.customExercises, to: storage.url("exercises")); try storage.save(newBody, to: storage.url("body"))
            try storage.save(newMeasurements, to: storage.url("measurements"))
        } catch {
            for s in f.sessions where !old.contains(where: { $0.id == s.id }) { storage.remove(storage.sessionURL(s.id)) }
            for s in old { write(s, to: storage.sessionURL(s.id)) }
            if let profile { write(profile, "profile") } else { storage.remove(storage.url("profile")) }
            write(routines, "routines"); write(customExercises, "exercises"); write(bodyMetrics, "body"); writeMeasurements()
            throw BackupProblem(message: "There was no room to save the backup. Nothing was changed.")
        }
        for s in old where !keep.contains(s.id) { storage.remove(storage.sessionURL(s.id)) }
        profile = p; routines = newRoutines; customExercises = f.customExercises; bodyMetrics = newBody; bodyMeasurements = newMeasurements
        sessions = f.sessions.filter { $0.endedAt != nil }.sorted { $0.startedAt > $1.startedAt }; active = open.first
        active?.source = nil // it goes on here, wherever it was started
        setRest(nil); setStopwatch(nil); rebuildLibrary()
        onWorkoutChange?(active, nil); onDataChange?()
        return "Restored \(plural(sessions.count, "workout")) and \(plural(routines.count, "routine"))."
    }
    /// One row per set, newest workout first.
    public func exportCSV() -> Data {
        let u = unit; let f = ISO8601DateFormatter(); f.timeZone = .current
        var rows = ["Date,Workout,Exercise,Set,Type,Weight (\(u.rawValue)),Reps,Seconds,Reps in reserve,Pain,Note,Distance (\(Cardio.distanceUnit(nil, u).rawValue))"]
        for s in sessions { let date = f.string(from: s.startedAt.date)
            for e in s.exercises { let timed = byId[e.exerciseId]?.measure == .seconds
            for (i, x) in e.sets.enumerated() where x.done {
                let cells: [String] = [date, CSV.field(s.name), CSV.field(name(e.exerciseId)), String(i + 1), x.type.rawValue, numText(fromKg(x.weightKg, u)), timed ? "" : String(x.reps), timed ? String(x.reps) : "", x.rir.map { String($0) } ?? "", x.pain == true ? "yes" : "", CSV.field(e.note ?? ""), x.distanceM.map { numText(Cardio.fromMeters($0, Cardio.distanceUnit(nil, u))) } ?? ""]
                rows.append(cells.joined(separator: ","))
            } } }
        return Data(("\u{FEFF}" + rows.joined(separator: "\r\n") + "\r\n").utf8)
    }
    public func deleteEverything() {
        storage.remove(storage.root); _ = Storage(root: storage.root)
        profile = nil; routines = []; sessions = []; active = nil; rest = nil; stopwatch = nil; customExercises = []; bodyMetrics = []; bodyMeasurements = []
        rebuildLibrary(); onWipe?(); onWorkoutChange?(nil, nil); onDataChange?()
    }
    /// The iPhone was cleared at `at`. Workouts started here after that are not part of what was deleted, so they stay.
    public func wipe(from at: Millis) {
        let keep = sessions.filter { $0.startedAt > at }, open = active.flatMap { $0.startedAt > at ? $0 : nil }, timer = rest, settings = profile, extra = customExercises
        deleteEverything()
        guard !keep.isEmpty || open != nil else { return }
        // A workout in progress cannot be finished without settings.
        if let settings { profile = settings; write(settings, "profile") }
        customExercises = extra; write(extra, "exercises"); rebuildLibrary()
        for s in keep { insert(s) }
        if let open { active = open; setRest(timer); writeActive() }
        onDataChange?()
    }

    // MARK: Watch
    /// nil before setup is finished.
    public func watchPayload(recent: Int = 40) -> WatchPayload? {
        guard let profile else { return nil }
        let slim = sessions.prefix(recent).map { s -> Session in var s = s; s.review = nil; s.note = nil; return s }
        return WatchPayload(profile: profile, routines: routines, customExercises: customExercises, sessions: slim, sentAt: nowMs())
    }
    /// Watch side: takes the iPhone's data, keeping workouts the iPhone has not seen yet.
    public func apply(_ p: WatchPayload, unsent: Set<String>) {
        profile = p.profile; routines = p.routines; customExercises = p.customExercises
        let keep = sessions.filter { s in unsent.contains(s.id) && !p.sessions.contains { $0.id == s.id } }
        for s in sessions where !keep.contains(where: { $0.id == s.id }) { storage.remove(storage.sessionURL(s.id)) }
        sessions = (p.sessions + keep).sorted { $0.startedAt > $1.startedAt }
        for s in p.sessions { write(s, to: storage.sessionURL(s.id)) }
        write(p.profile, "profile"); write(routines, "routines"); write(customExercises, "exercises"); rebuildLibrary()
    }
    /// iPhone side: adds a workout finished on the Watch. Safe to call twice; the iPhone's copy wins. True if it was new.
    @discardableResult public func receive(_ s: Session) -> Bool {
        if let mine = session(s.id), mine.heartZones == nil, let z = s.heartZones { liveZones(s.id, z) }
        guard s.endedAt != nil, session(s.id) == nil, active?.id != s.id else { return false }
        var s = s
        if s.review == nil, let p = profile { s.review = Coach.reviewSession(s, previous: sessions.filter { $0.startedAt < s.startedAt }, library: library, profile: p, now: s.endedAt ?? nowMs()) }
        insert(s); onDataChange?(); return true
    }

    /// Writes a finished workout again. True only if it is safely on disk, which is what the Watch needs to hear before it drops its copy.
    public func persist(_ id: String) -> Bool {
        guard let s = session(id) else { return false }
        do { try storage.save(s, to: storage.sessionURL(id)); return true }
        catch { saveError = "That change could not be saved. Your iPhone may be out of space."; return false }
    }

    // MARK: Live link. Called by LiveLink only.
    func liveShow(_ s: Session, rest r: RestState?, exercises: [Exercise]) {
        guard active == nil || active?.id == s.id else { return }
        learn(exercises)
        if rest != r { setRest(r) }
        active = s; writeActive()
    }
    /// Stores a finished workout as the other device has it.
    func liveFinish(_ s: Session, exercises: [Exercise] = []) {
        learn(exercises)
        var s = s; let old = session(s.id)
        if s.review == nil, let p = profile { s.review = Coach.reviewSession(s, previous: sessions.filter { $0.startedAt < s.startedAt && $0.id != s.id }, library: library, profile: p, now: s.endedAt ?? nowMs()) }
        guard s != old else { return }
        sessions.removeAll { $0.id == s.id }; insert(s)
        if active?.id == s.id { active = nil; setRest(nil); setStopwatch(nil); onWorkoutChange?(nil, nil) }
        if old == nil { onFinish?(s) }
        onDataChange?()
    }
    /// Adds the time in zones to a finished workout and leaves the rest of it alone.
    func liveZones(_ id: String, _ z: HeartZoneTime) {
        guard let i = sessions.firstIndex(where: { $0.id == id }), sessions[i].heartZones != z else { return }
        sessions[i].heartZones = z; write(sessions[i], to: storage.sessionURL(id)); onDataChange?()
    }
    func liveDrop(_ id: String) { if active?.id == id { discardWorkout() } }
    /// Custom exercises made on the other device during the workout.
    private func learn(_ list: [Exercise]) {
        let new = list.filter { byId[$0.id] == nil }
        if !new.isEmpty { customExercises += new; write(customExercises, "exercises"); rebuildLibrary() }
    }

    // MARK: Private
    private func moved<T>(_ list: [T], from: IndexSet, to: Int) -> [T] {
        let picked = from.filter { $0 < list.count }.map { list[$0] }
        var out = list.enumerated().filter { !from.contains($0.offset) }.map(\.element)
        out.insert(contentsOf: picked, at: min(out.count, max(0, to - from.filter { $0 < to }.count))); return out
    }
    private func change(_ entryId: String, _ edit: (inout SessionExercise) -> Void) {
        guard var s = active, let i = s.exercises.firstIndex(where: { $0.id == entryId }) else { return }
        edit(&s.exercises[i]); active = s; writeActive()
    }
    private func insert(_ s: Session) { sessions.insert(s, at: sessions.firstIndex { $0.startedAt <= s.startedAt } ?? sessions.count); write(s, to: storage.sessionURL(s.id)) }
    private func setRest(_ r: RestState?) { rest = r; if let r { write(r, "rest") } else { storage.remove(storage.url("rest")) } }
    func setStopwatch(_ w: CardioStopwatch?) { stopwatch = w; if let w { write(w, "stopwatch") } else { storage.remove(storage.url("stopwatch")) } }
    /// Its set was logged, removed or belongs to an earlier workout.
    private func dropOldStopwatch() {
        guard let w = stopwatch, active?.exercises.contains(where: { $0.sets.contains { $0.id == w.setId && !$0.done } }) != true else { return }
        setStopwatch(nil)
    }
    private func writeActive() { dropOldStopwatch(); if let s = active { write(s, to: storage.sessionURL(s.id)) }; onWorkoutChange?(active, rest) }
    private func writeRoutines() { write(routines, "routines"); onDataChange?() }
    private func rebuildLibrary() {
        library = (Library.builtIn + customExercises).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        byId = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { _, b in b })
    }
    private func write<T: Encodable>(_ v: T, _ name: String) { write(v, to: storage.url(name)) }
    private func write<T: Encodable>(_ v: T, to url: URL) {
        do { try storage.save(v, to: url) } catch { saveError = "That change could not be saved. Your iPhone may be out of space." }
    }
}
