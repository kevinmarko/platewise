import Foundation

// Workout ideas: whole routines picked by hand, each with the reasons it is built that way. The words
// and the exercises live in Resources/ideas.json. docs/WORKOUT_IDEAS.md says where the reasons come from.

public enum IdeaGroup: String, Codable, CaseIterable, Sendable {
    case start, muscle, strength, short, home, single

    public var title: String {
        switch self {
        case .start: "Start Here"
        case .muscle: "Build Muscle"
        case .strength: "Get Stronger"
        case .short: "Short on Time"
        case .home: "At Home"
        case .single: "One Workout"
        }
    }
}

public struct WorkoutIdea: Codable, Identifiable, Hashable, Sendable {
    public struct Item: Codable, Hashable, Sendable {
        public var exerciseId: String
        public var sets: Int
        /// Lowest and highest reps, or seconds for a timed exercise.
        public var reps: [Int]
        public var rir: Int
        public var rest: Int
        /// Neighbours with the same letter are done back to back.
        public var pair: String?

        enum CodingKeys: String, CodingKey { case exerciseId = "x", sets, reps, rir, rest, pair }
    }
    public struct Day: Codable, Hashable, Sendable {
        public var name: String
        public var exercises: [Item]
    }

    public var id: String
    public var group: IdeaGroup
    public var name: String
    public var summary: String
    /// Ready-made routines carry a style, which also holds them back after a worrying health answer.
    public var style: StyleID
    public var why: [String]
    public var days: [Day]

    /// The idea as a routine of the lifter's own. Every call gives new ids, so it can be added twice.
    public func routine(now: Millis = nowMs()) -> Routine {
        let days = days.map { day in
            RoutineDay(name: day.name, exercises: day.exercises.map { item in
                RoutineExercise(exerciseId: item.exerciseId, sets: item.sets, repLo: item.reps.first ?? 8, repHi: item.reps.last ?? 12,
                                rir: item.rir, restSec: item.rest, supersetGroup: item.pair)
            })
        }
        return Routine(name: name, goal: Coach.style(style).goal, coachId: style, days: days, rationale: why, createdAt: now, updatedAt: now)
    }

    /// Minutes for the longest workout.
    public var minutes: Int { routine(now: 0).days.map { Coach.estimateMinutes($0.exercises) }.max() ?? 0 }
}

/// What a lifter should know before adding an idea. Nothing here stops them: they can change exercises.
public struct IdeaFit: Hashable, Sendable {
    public var missingEquipment: [Equipment] = []
    /// Exercises that load an area the lifter asked to go easy on.
    public var loadsSoreAreas: [String] = []
    /// Exercises rated for more experience than the lifter has.
    public var aboveExperience: [String] = []
}

public enum IdeaGate: Equatable, Sendable {
    /// The health questions have not been answered, or are over a year old.
    case askHealth
    /// The answers say to see a clinician first.
    case refer([String])
    /// The answers call for a lighter start than a fixed routine gives.
    case light([String])
    case open
}

public enum IdeaLibrary {
    public static let shared: [WorkoutIdea] = {
        guard let url = Bundle.module.url(forResource: "ideas", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([WorkoutIdea].self, from: data)
        else { return [] }
        return list
    }()

    public static func ideas(in group: IdeaGroup) -> [WorkoutIdea] { shared.filter { $0.group == group } }

    /// These routines set the exercises and effort for the lifter, so the health answers come first,
    /// the same as for other ready-made routines.
    public static func gate(_ profile: Profile, now: Millis = nowMs()) -> IdeaGate {
        if profile.screeningAt == 0 || Coach.screeningIsOld(profile, now) { return .askHealth }
        let result = Coach.assessScreening(profile.screening)
        if result.status == .refer { return .refer(result.messages) }
        if result.maxEffort == .light { return .light(result.messages) }
        return .open
    }

    public static func fit(_ idea: WorkoutIdea, profile: Profile, library: [Exercise]) -> IdeaFit {
        let byId = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let used = idea.days.flatMap(\.exercises).compactMap { byId[$0.exerciseId] }.uniqued()
        let needed = Set(used.flatMap(\.equipment))
        var fit = IdeaFit()
        fit.missingEquipment = Equipment.allCases.filter { $0 != .bodyweight && needed.contains($0) && !profile.equipment.contains($0) }
        fit.loadsSoreAreas = used.filter { $0.stresses.contains(where: profile.limitations.contains) }.map(\.name)
        fit.aboveExperience = used.filter { K.rank($0.minExperience) > K.rank(profile.experience) }.map(\.name)
        return fit
    }
}
