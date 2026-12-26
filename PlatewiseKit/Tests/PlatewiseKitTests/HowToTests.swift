import XCTest
@testable import PlatewiseKit

final class HowToTests: XCTestCase {
    private let guides = HowToLibrary.shared
    private let movements = MovementLibrary.shared

    func testEveryBuiltInExerciseHasAGuide() {
        let ids = Set(Library.builtIn.map(\.id))
        XCTAssertEqual(Set(guides.keys), ids)
    }

    func testGuidesAreCompleteAndShortEnoughToReadMidWorkout() {
        for (id, guide) in guides {
            XCTAssertFalse(guide.setup.isEmpty, id)
            XCTAssertTrue((1...2).contains(guide.steps.count), id)
            XCTAssertFalse(guide.mistakes.isEmpty, id)
            XCTAssertLessThanOrEqual(guide.setup.count, 120, "\(id) set up is too long")
            for line in guide.steps { XCTAssertLessThanOrEqual(line.count, 100, "\(id): \(line)") }
            for line in guide.mistakes { XCTAssertLessThanOrEqual(line.count, 80, "\(id): \(line)") }
            for line in [guide.setup] + guide.steps + guide.mistakes {
                XCTAssertNil(line.range(of: #"\b(coach|plan)\b"#, options: [.regularExpression, .caseInsensitive]), "\(id): \(line)")
            }
        }
    }

    /// Timed exercises are holds or carries, except the mountain climber, which alternates legs.
    func testHoldsMatchTimedExercises() {
        for exercise in Library.builtIn where exercise.id != "mountain-climber" {
            XCTAssertEqual(guides[exercise.id]?.isHold, exercise.measure == .seconds, exercise.id)
        }
    }

    func testRepChaptersGoOutAndComeBack() throws {
        let squat = try XCTUnwrap(guides["barbell-back-squat"])
        let walk = HowToWalkthrough(guide: squat, template: movements.template(for: "barbell-back-squat"))
        XCTAssertEqual(walk.chapters.map(\.title), ["Set up", "Move", "Return"])
        XCTAssertEqual(walk.chapters.map(\.from), [0, 0, 0.5])
        XCTAssertEqual(walk.chapters.map(\.to), [0, 0.5, 1])
        XCTAssertEqual(walk.chapters[0].motion, 0)
        for chapter in walk.chapters.dropFirst() {
            XCTAssertGreaterThan(chapter.motion, 0)
            XCTAssertGreaterThan(chapter.seconds, chapter.motion, "there is a pause after the movement")
        }
    }

    func testCarriesKeepWalkingAndHoldsStay() throws {
        let carry = try XCTUnwrap(guides["farmer-carry"])
        let walking = HowToWalkthrough(guide: carry, template: movements.template(for: "farmer-carry")).chapters[1]
        XCTAssertEqual(walking.title, "Walk")
        XCTAssertTrue(walking.repeats)
        XCTAssertEqual(walking.phase(after: walking.motion * 1.25), 0.25, accuracy: 0.001)

        let plank = try XCTUnwrap(guides["plank"])
        let hold = HowToWalkthrough(guide: plank, template: movements.template(for: "plank")).chapters[1]
        XCTAssertEqual(hold.title, "Hold")
        XCTAssertFalse(hold.repeats)
        XCTAssertEqual(hold.phase(after: 1000), 0.5)
    }

    func testAlternatingCycleShowsBothSides() throws {
        let guide = try XCTUnwrap(guides["dead-bug"])
        let walk = HowToWalkthrough(guide: guide, template: movements.template(for: "dead-bug"))
        XCTAssertEqual(walk.chapters.map(\.to), [0, 0.25, 1])
        XCTAssertEqual(walk.chapters[2].from, 0.25)
    }

    func testPositionFindsTheChapterAndWraps() throws {
        let guide = try XCTUnwrap(guides["dumbbell-curl"])
        let walk = HowToWalkthrough(guide: guide, template: movements.template(for: "dumbbell-curl"))
        XCTAssertEqual(walk.position(at: 0).chapter, 0)
        for chapter in walk.chapters {
            let here = walk.position(at: walk.start(of: chapter.id) + 0.1)
            XCTAssertEqual(here.chapter, chapter.id)
            XCTAssertEqual(here.elapsed, 0.1, accuracy: 0.001)
        }
        XCTAssertEqual(walk.position(at: walk.total + 0.1).chapter, 0)
        XCTAssertEqual(walk.position(at: -0.1).chapter, walk.chapters.count - 1)
    }

    /// Exercises without a drawing still get all their steps, with a still figure.
    func testGuideWithoutADrawing() throws {
        XCTAssertNil(movements.template(for: "band-pull-apart"))
        let guide = try XCTUnwrap(guides["band-pull-apart"])
        let walk = HowToWalkthrough(guide: guide, template: nil)
        XCTAssertEqual(walk.chapters.count, 3)
        XCTAssertTrue(walk.chapters.allSatisfy { $0.motion == 0 && $0.seconds >= 3 })
    }
}
