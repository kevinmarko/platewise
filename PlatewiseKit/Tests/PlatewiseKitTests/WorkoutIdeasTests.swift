import XCTest
@testable import PlatewiseKit

final class WorkoutIdeasTests: XCTestCase {
    private let lib = Library.builtIn
    private var byId: [String: Exercise] { Dictionary(uniqueKeysWithValues: lib.map { ($0.id, $0) }) }
    private var ideas: [WorkoutIdea] { IdeaLibrary.shared }

    private func idea(_ id: String) throws -> WorkoutIdea { try XCTUnwrap(ideas.first { $0.id == id }) }

    /// Weekly sets and days per muscle; a helping muscle counts half a set, as on the Progress screen.
    private func week(_ idea: WorkoutIdea) -> (sets: [Muscle: Double], days: [Muscle: Int]) {
        var sets: [Muscle: Double] = [:], days: [Muscle: Int] = [:]
        for day in idea.days {
            var today = Set<Muscle>()
            for item in day.exercises {
                guard let ex = byId[item.exerciseId] else { continue }
                for c in Coach.credit(ex) { sets[c.muscle, default: 0] += c.credit * Double(item.sets); today.insert(c.muscle) }
            }
            for m in today { days[m, default: 0] += 1 }
        }
        return (sets, days)
    }

    func testEveryGroupHasIdeasAndIdsAreUnique() {
        XCTAssertFalse(ideas.isEmpty, "ideas.json did not load")
        for group in IdeaGroup.allCases { XCTAssertFalse(IdeaLibrary.ideas(in: group).isEmpty, group.title) }
        XCTAssertEqual(Set(ideas.map(\.id)).count, ideas.count)
    }

    func testEveryExerciseExistsWithSensibleNumbers() {
        for idea in ideas {
            XCTAssertFalse(idea.why.isEmpty, idea.id)
            for day in idea.days {
                XCTAssertTrue((1...K.maxExercises).contains(day.exercises.count), "\(idea.id) \(day.name)")
                XCTAssertEqual(Set(day.exercises.map(\.exerciseId)).count, day.exercises.count, "\(idea.id) repeats an exercise")
                for item in day.exercises {
                    let where_ = "\(idea.id): \(item.exerciseId)"
                    guard let ex = byId[item.exerciseId] else { XCTFail("unknown exercise in \(where_)"); continue }
                    XCTAssertEqual(item.reps.count, 2, where_)
                    XCTAssertLessThanOrEqual(item.reps.first ?? 0, item.reps.last ?? 0, where_)
                    XCTAssertTrue((2...4).contains(item.sets), where_)
                    XCTAssertTrue((1...4).contains(item.rir), where_)
                    XCTAssertTrue((45...180).contains(item.rest), where_)
                    if ex.measure == .seconds { XCTAssertGreaterThanOrEqual(item.reps.first ?? 0, 20, where_) }
                }
            }
        }
    }

    func testPairsSitTogether() {
        for idea in ideas {
            for day in idea.routine(now: 0).days {
                var tidied = day.exercises
                RoutineLogic.tidySupersets(&tidied)
                XCTAssertEqual(tidied, day.exercises, "\(idea.id) \(day.name)")
            }
        }
    }

    func testWeeklyRoutinesTrainTheMainMusclesTwice() {
        let main: [Muscle] = [.chest, .back, .lats, .shoulders, .quads, .hamstrings, .glutes]
        for idea in ideas where idea.group != .single {
            let days = week(idea).days
            for m in main { XCTAssertGreaterThanOrEqual(days[m] ?? 0, 2, "\(idea.id): \(m.label)") }
        }
    }

    func testNothingGoesPastTheWeeklyCap() {
        for idea in ideas {
            for (m, sets) in week(idea).sets {
                XCTAssertLessThanOrEqual(sets, K.weeklySetCap * K.totalCapFactor, "\(idea.id): \(m.label)")
            }
        }
    }

    /// The claims the wording makes.
    func testClaimsInTheWording() throws {
        let four = week(try idea("upper-lower-4")).sets
        for m in K.majorMuscles { XCTAssertGreaterThanOrEqual(four[m] ?? 0, 10, "upper-lower-4: \(m.label)") }
        for day in try idea("pairs-30").routine(now: 0).days {
            XCTAssertLessThanOrEqual(Coach.estimateMinutes(day.exercises), 33, day.name)
        }
        var push = 0, pull = 0
        for item in try idea("pull-heavy-upper").days.flatMap(\.exercises) {
            let ex = try XCTUnwrap(byId[item.exerciseId])
            if Coach.isPush(ex) { push += item.sets }
            if Coach.isPull(ex) { pull += item.sets }
        }
        XCTAssertGreaterThan(pull, push * 2)
    }

    func testRoutineCarriesStyleReasonsAndFreshIds() throws {
        let big = try idea("big-three-3")
        let a = big.routine(now: 5), b = big.routine(now: 5)
        XCTAssertEqual(a.coachId, .strength)
        XCTAssertEqual(a.goal, .strength)
        XCTAssertEqual(a.rationale, big.why)
        XCTAssertEqual(a.days.count, 3)
        XCTAssertNotEqual(a.id, b.id)
        XCTAssertNotEqual(a.days[0].exercises[0].id, b.days[0].exercises[0].id)
    }

    func testGate() {
        let now = 1_000 * dayMs
        var p = Profile()
        XCTAssertEqual(IdeaLibrary.gate(p, now: now), .askHealth)
        p.screeningAt = now - 366 * dayMs
        XCTAssertEqual(IdeaLibrary.gate(p, now: now), .askHealth)
        p.screeningAt = now - dayMs
        XCTAssertEqual(IdeaLibrary.gate(p, now: now), .open)
        p.screening = ScreeningAnswers(active: false)
        guard case .light = IdeaLibrary.gate(p, now: now) else { return XCTFail("expected a lighter start") }
        p.screening = ScreeningAnswers(symptoms: true)
        guard case .refer = IdeaLibrary.gate(p, now: now) else { return XCTFail("expected a referral") }
    }

    func testFitNamesWhatIsMissingSoreOrTooAdvanced() throws {
        var p = Profile()
        p.equipment = [.bodyweight, .dumbbell]
        p.experience = .new
        p.limitations = [.knee]
        let fit = IdeaLibrary.fit(try idea("power-2"), profile: p, library: lib)
        XCTAssertTrue(fit.missingEquipment.contains(.barbell))
        XCTAssertFalse(fit.missingEquipment.contains(.dumbbell))
        XCTAssertFalse(fit.loadsSoreAreas.isEmpty)
        XCTAssertTrue(fit.aboveExperience.contains("Push press"))

        p.equipment = Equipment.allCases
        p.experience = .advanced
        p.limitations = []
        XCTAssertEqual(IdeaLibrary.fit(try idea("power-2"), profile: p, library: lib), IdeaFit())
    }
}
