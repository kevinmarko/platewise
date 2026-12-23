import Foundation

public struct WarmupSet: Codable, Hashable, Sendable { public var weightKg: Double; public var reps: Int; public init(weightKg: Double, reps: Int) { self.weightKg = weightKg; self.reps = reps } }
public struct Substitute: Codable, Hashable, Sendable { public var exercise: Exercise; public var why: String; public init(exercise: Exercise, why: String) { self.exercise = exercise; self.why = why } }
public struct RoutineHint: Codable, Hashable, Sendable { public enum Level: String, Codable, Sendable { case info, warn }; public var level: Level; public var text: String; public init(level: Level, text: String) { self.level = level; self.text = text } }
public enum CoachError: Error, Equatable { case screeningRefer, screeningStale }

/// The training rules, ported from the web app. Pure functions; time is passed in. Signatures are fixed.
public enum Coach {
    public static let styles: [TrainingStyle] = []
    public static func style(_ id: StyleID) -> TrainingStyle { styles.first { $0.id == id }! }
    public static func assessScreening(_ a: ScreeningAnswers) -> ScreeningResult { fatalError("port") }
    public static func buildPlan(profile: Profile, library: [Exercise], now: Millis) throws -> Routine { fatalError("port") }
    /// sessions = finished sessions, newest first (everywhere below).
    public static func prescribe(_ re: RoutineExercise, exercise: Exercise, sessions: [Session], profile: Profile, now: Millis) -> Prescription { fatalError("port") }
    public static func warmupSets(workingKg: Double, exercise: Exercise, profile: Profile) -> [WarmupSet] { fatalError("port") }
    public static func getsWarmup(restSec: Int, exercise: Exercise) -> Bool { fatalError("port") }
    /// 0 when the lift does not use the lifter's straight bar; draw plates only when above 0.
    public static func barFor(_ ex: Exercise, _ profile: Profile) -> Double { fatalError("port") }
    public static func checkDeload(sessions: [Session], library: [Exercise], profile: Profile, now: Millis) -> DeloadAdvice { fatalError("port") }
    public static func substitutes(for ex: Exercise, library: [Exercise], profile: Profile) -> [Substitute] { fatalError("port") }
    public static func weeklyVolume(sessions: [Session], library: [Exercise], profile: Profile, weekStart: Millis) -> [MuscleVolume] { fatalError("port") }
    public static func e1rm(weightKg: Double, reps: Int) -> Double? { fatalError("port") }
    /// One entry each time a best was beaten, oldest first.
    public static func personalRecords(_ sessions: [Session], library: [Exercise]) -> [PersonalRecord] { fatalError("port") }
    public static func currentBests(_ sessions: [Session], library: [Exercise]) -> [PersonalRecord] { fatalError("port") }
    public static func reviewSession(_ s: Session, previous: [Session], library: [Exercise], profile: Profile, now: Millis) -> [ReviewNote] { fatalError("port") }
    public static func isHardSet(_ s: SetLog) -> Bool { fatalError("port") }
    public static func estimateMinutes(_ ex: [RoutineExercise]) -> Int { fatalError("port") }
    public static func checkRoutine(_ r: Routine, library: [Exercise]) -> [RoutineHint] { fatalError("port") }
}
