import Foundation

// The JSON shape matches the Platewise web app field for field, so its backups open here.
// Weights are kilograms. Times are milliseconds since 1970.
public typealias Millis = Double

public enum WeightUnit: String, Codable, CaseIterable, Sendable { case lb, kg }
public enum Goal: String, Codable, CaseIterable, Sendable { case strength, muscle, general }
public enum Experience: String, Codable, CaseIterable, Sendable { case new, novice, intermediate, advanced }
/// Training style behind ready-made routines. The raw values are historical ids from the web app.
public enum StyleID: String, Codable, CaseIterable, Sendable { case strength = "mara", muscle = "dex", basics = "june", short = "ivo" }
public enum Equipment: String, Codable, CaseIterable, Sendable { case bodyweight, barbell, dumbbell, machine, cable, kettlebell, band, pullupBar = "pullup-bar", bench }
public enum Muscle: String, Codable, CaseIterable, Sendable { case chest, back, lats, shoulders, biceps, triceps, forearms, quads, hamstrings, glutes, calves, core, lowerBack = "lower-back", traps, adductors }
public enum Pattern: String, Codable, CaseIterable, Sendable { case squat, hinge, lunge, hPush = "h-push", vPush = "v-push", hPull = "h-pull", vPull = "v-pull", carry, core, isolation }
public enum Limitation: String, Codable, CaseIterable, Sendable { case knee, lowerBack = "lower-back", shoulder, elbow, wrist, hip, neck, ankle }
public enum SetType: String, Codable, CaseIterable, Sendable { case warmup, working, drop, failure }
/// How weight is entered. perHand = one dumbbell; bodyweight = added load.
public enum Loading: String, Codable, CaseIterable, Sendable { case barbell, perHand = "per-hand", stack, bodyweight, single }
public enum Measure: String, Codable, CaseIterable, Sendable { case reps, seconds }
public enum Accent: String, Codable, CaseIterable, Sendable { case lime, red, blue, green, yellow }

public struct Exercise: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var aliases: [String]?
    public var pattern: Pattern
    public var primary: [Muscle]
    public var secondary: [Muscle]
    /// All of these are needed.
    public var equipment: [Equipment]
    public var loading: Loading
    /// For .seconds, SetLog.reps holds seconds.
    public var measure: Measure
    public var compound: Bool
    public var unilateral: Bool?
    public var stresses: [Limitation]
    public var minExperience: Experience
    public var cues: [String]
    public var custom: Bool?
    /// Logged with a time and a distance; the measure is then .seconds. Missing means no. See Cardio.
    public var cardio: Bool?
    public init(id: String, name: String, aliases: [String]? = nil, pattern: Pattern, primary: [Muscle], secondary: [Muscle] = [], equipment: [Equipment], loading: Loading, measure: Measure = .reps, compound: Bool, unilateral: Bool? = nil, stresses: [Limitation] = [], minExperience: Experience = .new, cues: [String] = [], custom: Bool? = nil, cardio: Bool? = nil) {
        self.id = id; self.name = name; self.aliases = aliases; self.pattern = pattern; self.primary = primary; self.secondary = secondary; self.equipment = equipment; self.loading = loading
        self.measure = measure; self.compound = compound; self.unilateral = unilateral; self.stresses = stresses; self.minExperience = minExperience; self.cues = cues; self.custom = custom; self.cardio = cardio
    }
}

public struct RoutineExercise: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var exerciseId: String
    public var sets: Int
    public var repLo: Int
    public var repHi: Int
    /// Target reps in reserve.
    public var rir: Int
    public var restSec: Int
    /// Neighbours sharing a value are done back to back.
    public var supersetGroup: String?
    public var note: String?
    /// A weight typed into the routine. The next workout starts from it; once the exercise is logged, what you lifted takes over.
    public var weightKg: Double?
    /// When `weightKg` was typed, to tell it apart from workouts logged since.
    public var weightSetAt: Millis?
    public init(id: String = uid(), exerciseId: String, sets: Int, repLo: Int, repHi: Int, rir: Int, restSec: Int, supersetGroup: String? = nil, note: String? = nil, weightKg: Double? = nil, weightSetAt: Millis? = nil) {
        self.id = id; self.exerciseId = exerciseId; self.sets = sets; self.repLo = repLo; self.repHi = repHi; self.rir = rir; self.restSec = restSec; self.supersetGroup = supersetGroup; self.note = note
        self.weightKg = weightKg; self.weightSetAt = weightSetAt
    }
}
/// One workout inside a routine.
public struct RoutineDay: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var exercises: [RoutineExercise]
    public init(id: String = uid(), name: String, exercises: [RoutineExercise] = []) { self.id = id; self.name = name; self.exercises = exercises }
}
public struct Routine: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var goal: Goal
    /// Set only on ready-made routines.
    public var coachId: StyleID?
    public var days: [RoutineDay]
    public var rationale: [String]?
    public var createdAt: Millis
    public var updatedAt: Millis
    public init(id: String = uid(), name: String, goal: Goal, coachId: StyleID? = nil, days: [RoutineDay], rationale: [String]? = nil, createdAt: Millis = nowMs(), updatedAt: Millis = nowMs()) {
        self.id = id; self.name = name; self.goal = goal; self.coachId = coachId; self.days = days; self.rationale = rationale; self.createdAt = createdAt; self.updatedAt = updatedAt
    }
    /// What to call a workout on screen: a lone workout carries the routine's name.
    public func title(of day: RoutineDay) -> String { days.count == 1 ? name : day.name }
}

public struct SetLog: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var type: SetType
    public var weightKg: Double
    public var reps: Int
    public var rir: Int?
    public var pain: Bool?
    public var done: Bool
    public var completedAt: Millis?
    /// Metres, for cardio. nil when none was given.
    public var distanceM: Double?
    public init(id: String = uid(), type: SetType = .working, weightKg: Double, reps: Int, rir: Int? = nil, pain: Bool? = nil, done: Bool = false, completedAt: Millis? = nil, distanceM: Double? = nil) {
        self.id = id; self.type = type; self.weightKg = weightKg; self.reps = reps; self.rir = rir; self.pain = pain; self.done = done; self.completedAt = completedAt; self.distanceM = Cardio.clean(distanceM)
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); type = try c.decode(SetType.self, forKey: .type)
        weightKg = try c.decode(Double.self, forKey: .weightKg)
        // The web app allows fractional counts from imported files.
        reps = clampedInt(try c.decode(Double.self, forKey: .reps))
        rir = try c.decodeIfPresent(Double.self, forKey: .rir).map(clampedInt)
        pain = try c.decodeIfPresent(Bool.self, forKey: .pain); done = try c.decode(Bool.self, forKey: .done)
        completedAt = try c.decodeIfPresent(Double.self, forKey: .completedAt)
        distanceM = Cardio.clean(try c.decodeIfPresent(Double.self, forKey: .distanceM))
    }
}
func clampedInt(_ v: Double) -> Int { v.isFinite ? Int(min(1_000_000, max(-1_000_000, v)).rounded()) : 0 }

public struct Target: Codable, Hashable, Sendable {
    public var sets: Int
    public var repLo: Int
    public var repHi: Int
    public var rir: Int
    public var restSec: Int
    public var supersetGroup: String?
    public init(sets: Int, repLo: Int, repHi: Int, rir: Int, restSec: Int, supersetGroup: String? = nil) { self.sets = sets; self.repLo = repLo; self.repHi = repHi; self.rir = rir; self.restSec = restSec; self.supersetGroup = supersetGroup }
}
public enum Decision: String, Codable, Sendable { case start, addWeight = "add-weight", addReps = "add-reps", hold, backOff = "back-off", deload }
public struct Prescription: Codable, Hashable, Sendable {
    /// nil = no history: the lifter picks a starting weight.
    public var weightKg: Double?
    /// One entry per working set.
    public var reps: [Int]
    public var rir: Int
    public var decision: Decision
    /// One plain sentence with the real numbers.
    public var reason: String
    /// The weight you were on, when this place could not load it. A place that can carries on from there.
    public var heldBackKg: Double?
    public init(weightKg: Double?, reps: [Int], rir: Int, decision: Decision, reason: String, heldBackKg: Double? = nil) { self.weightKg = weightKg; self.reps = reps; self.rir = rir; self.decision = decision; self.reason = reason; self.heldBackKg = heldBackKg }
}
public struct SessionExercise: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var exerciseId: String
    public var target: Target?
    public var prescription: Prescription?
    public var substitutedFrom: String?
    public var note: String?
    public var sets: [SetLog]
    public init(id: String = uid(), exerciseId: String, target: Target? = nil, prescription: Prescription? = nil, substitutedFrom: String? = nil, note: String? = nil, sets: [SetLog] = []) {
        self.id = id; self.exerciseId = exerciseId; self.target = target; self.prescription = prescription; self.substitutedFrom = substitutedFrom; self.note = note; self.sets = sets
    }
}
public struct ReviewNote: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable { case win, next, watch, refer }
    public var kind: Kind
    public var text: String
    public var exerciseId: String?
    public init(kind: Kind, text: String, exerciseId: String? = nil) { self.kind = kind; self.text = text; self.exerciseId = exerciseId }
}
public struct Session: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var routineId: String?
    public var dayId: String?
    public var startedAt: Millis
    /// nil = in progress.
    public var endedAt: Millis?
    public var isDeload: Bool?
    public var exercises: [SessionExercise]
    public var note: String?
    /// 1 fresh to 5 worn out.
    public var fatigue: Int?
    public var review: [ReviewNote]?
    /// "watch" when started there, nil on the iPhone. The device that starts a workout owns it (see LiveLink). Not in web backups.
    public var source: String?
    /// Counted by the Watch; nil without readings. Not in web backups.
    public var heartZones: HeartZoneTime?
    public init(id: String = uid(), name: String, routineId: String? = nil, dayId: String? = nil, startedAt: Millis = nowMs(), endedAt: Millis? = nil, isDeload: Bool? = nil, exercises: [SessionExercise] = [], note: String? = nil, fatigue: Int? = nil, review: [ReviewNote]? = nil, source: String? = nil) {
        self.id = id; self.name = name; self.routineId = routineId; self.dayId = dayId; self.startedAt = startedAt; self.endedAt = endedAt; self.isDeload = isDeload; self.exercises = exercises; self.note = note; self.fatigue = fatigue; self.review = review; self.source = source
    }
}

public struct ScreeningAnswers: Codable, Hashable, Sendable {
    public var symptoms: Bool
    public var condition: Bool
    public var active: Bool
    public var pregnantOrSurgery: Bool
    public var under18: Bool
    public var clearedByClinician: Bool?
    public init(symptoms: Bool = false, condition: Bool = false, active: Bool = true, pregnantOrSurgery: Bool = false, under18: Bool = false, clearedByClinician: Bool? = nil) {
        self.symptoms = symptoms; self.condition = condition; self.active = active; self.pregnantOrSurgery = pregnantOrSurgery; self.under18 = under18; self.clearedByClinician = clearedByClinician
    }
}
public struct ScreeningResult: Codable, Hashable, Sendable {
    public enum Status: String, Codable, Sendable { case clear, caution, refer }
    public enum Effort: String, Codable, Sendable { case normal, light }
    public var status: Status
    public var messages: [String]
    public var maxEffort: Effort
    public init(status: Status, messages: [String], maxEffort: Effort) { self.status = status; self.messages = messages; self.maxEffort = maxEffort }
}
public struct Profile: Codable, Hashable, Sendable {
    public var id: String = "me"
    public var name: String?
    public var unit: WeightUnit = .lb
    public var goal: Goal = .general
    public var experience: Experience = .novice
    /// Weekly goal, 2 to 6.
    public var daysPerWeek: Int = 3
    public var sessionMinutes: Int = 60
    public var equipment: [Equipment] = []
    public var limitations: [Limitation] = []
    public var coachId: StyleID = .basics
    public var screening = ScreeningAnswers()
    /// 0 = never asked. Only ready-made routines need it.
    public var screeningAt: Millis = 0
    /// The routine shown on Today.
    public var activeRoutineId: String?
    public var barKg: Double = 45 * kgPerLb
    public var smallestPlateKg: Double = 2.5 * kgPerLb
    /// Where you train, see Places.swift. Missing means one place, made from the three fields above and `equipment`.
    public var places: [Place]?
    public var placeId: String?
    public var sound: Bool = true
    public var keepAwake: Bool = true
    public var deloads: Bool = true
    /// Missing means on.
    public var suggestWeights: Bool?
    public var accent: Accent?
    public var deloadUntil: Millis?
    public var lastDeloadAt: Millis?
    public var deloadSnoozedAt: Millis?
    public var lastBackupAt: Millis?
    public var createdAt: Millis = nowMs()
    /// iPhone only; missing means off until the lifter turns it on.
    public var saveToHealth: Bool?
    /// iPhone only: show other apps' workouts from Apple Health in History. Missing means off.
    public var showHealthWorkouts: Bool?
    /// Open the Watch app when a workout starts on the iPhone. Missing means off.
    public var openWatchApp: Bool?
    /// Calendar weekdays (1 is Sunday) the lifter means to train. See TrainingDays.
    public var trainingDays: [Int]?
    /// iPhone only; missing means off.
    public var trainingReminders: Bool?
    /// Minutes after midnight. Missing means TrainingDays.defaultMinute.
    public var reminderMinute: Int?
    /// Missing means heart rate zones are off.
    public var heartMax: HeartMax?
    public init() {}
}
public struct BodyMetric: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var at: Millis
    public var weightKg: Double
    public init(id: String = uid(), at: Millis = nowMs(), weightKg: Double) { self.id = id; self.at = at; self.weightKg = weightKg }
}
public struct DeloadAdvice: Codable, Hashable, Sendable {
    public var due: Bool
    public var reason: String
    public var trigger: String?
    public init(due: Bool, reason: String, trigger: String? = nil) { self.due = due; self.reason = reason; self.trigger = trigger }
}
public struct MuscleVolume: Codable, Hashable, Sendable {
    public var muscle: Muscle
    public var sets: Double
    /// Low and high end.
    public var target: [Double]
    public init(muscle: Muscle, sets: Double, target: [Double]) { self.muscle = muscle; self.sets = sets; self.target = target }
}
public struct PersonalRecord: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable { case e1rm, weight, reps, distance }
    public var exerciseId: String
    public var kind: Kind
    public var value: Double
    public var weightKg: Double
    public var reps: Int
    public var at: Millis
    public var sessionId: String
    public init(exerciseId: String, kind: Kind, value: Double, weightKg: Double, reps: Int, at: Millis, sessionId: String) { self.exerciseId = exerciseId; self.kind = kind; self.value = value; self.weightKg = weightKg; self.reps = reps; self.at = at; self.sessionId = sessionId }
}
public struct TrainingStyle: Identifiable, Hashable, Sendable {
    public var id: StyleID
    public var name: String
    public var role: String
    public var goal: Goal
    public var bestFor: String
    public var approach: String
}
