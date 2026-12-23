import Foundation

public struct WarmupSet: Codable, Hashable, Sendable { public var weightKg: Double; public var reps: Int; public init(weightKg: Double, reps: Int) { self.weightKg = weightKg; self.reps = reps } }
public struct Substitute: Codable, Hashable, Sendable { public var exercise: Exercise; public var why: String; public init(exercise: Exercise, why: String) { self.exercise = exercise; self.why = why } }
public struct RoutineHint: Codable, Hashable, Sendable { public enum Level: String, Codable, Sendable { case info, warn }; public var level: Level; public var text: String; public init(level: Level, text: String) { self.level = level; self.text = text } }
public enum CoachError: Error, Equatable { case screeningRefer, screeningStale }

/// The training rules, ported from the web app (src/coach). Pure functions; time is passed in. Signatures are fixed.
/// Golden files made by the web engine prove the two agree: see Tests/PlatewiseKitTests/Goldens.
public enum Coach {
    public static let styles: [TrainingStyle] = StyleID.allCases.map(style)
    public static func style(_ id: StyleID) -> TrainingStyle {
        switch id {
        case .strength: TrainingStyle(id: id, name: "Strength", role: "Heavy lifts, long rests", goal: .strength, bestFor: "Getting stronger on the big lifts", approach: "Heavy key lifts first, low reps and long rests.")
        case .muscle: TrainingStyle(id: id, name: "Muscle", role: "More sets, 6 to 15 reps", goal: .muscle, bestFor: "Building muscle everywhere", approach: "Enough hard sets for every muscle each week, mostly 6 to 15 reps.")
        case .basics: TrainingStyle(id: id, name: "Basics", role: "Simple full-body workouts", goal: .general, bestFor: "Starting out, coming back, or training for health", approach: "Simple full-body workouts at a comfortable effort.")
        case .short: TrainingStyle(id: id, name: "Short sessions", role: "Paired exercises, less waiting", goal: .general, bestFor: "Good results from short workouts", approach: "One main lift, then pairs of exercises that do not get in each other's way.")
        }
    }
}
