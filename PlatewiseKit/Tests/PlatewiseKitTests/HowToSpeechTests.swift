import XCTest
@testable import PlatewiseKit

final class HowToSpeechTests: XCTestCase {
    private func lines(_ id: String, name: String) -> [String] {
        HowToSpeech.lines(name: name, guide: HowToLibrary.guide(for: id), template: MovementLibrary.shared.template(for: id))
    }

    func testReadsNameSetUpMoveReturnThenMistakes() {
        let spoken = lines("barbell-back-squat", name: "Barbell back squat")
        XCTAssertEqual(spoken.count, 5)
        XCTAssertEqual(spoken[0], "Barbell back squat.")
        XCTAssertTrue(spoken[1].hasPrefix("Set up. Set the bar"), spoken[1])
        XCTAssertTrue(spoken[2].hasPrefix("Move. "), spoken[2])
        XCTAssertTrue(spoken[3].hasPrefix("Return. "), spoken[3])
        XCTAssertEqual(spoken[4], "Watch out for: Hips shooting up first. Knees caving inward. Squatting without safety pins.")
    }

    func testHoldsAndCarriesUseTheirOwnTitles() {
        XCTAssertTrue(lines("plank", name: "Plank")[2].hasPrefix("Hold. "))
        XCTAssertTrue(lines("farmer-carry", name: "Farmer carry")[2].hasPrefix("Walk. "))
    }

    func testEveryGuideReadsAsWholeSentences() {
        for exercise in Library.builtIn {
            let spoken = lines(exercise.id, name: exercise.name)
            XCTAssertGreaterThan(spoken.count, 3, exercise.id)
            for line in spoken {
                XCTAssertTrue(line.hasSuffix(".") || line.hasSuffix("!") || line.hasSuffix("?"), "\(exercise.id): \(line)")
                XCTAssertFalse(line.contains(".."), "\(exercise.id): \(line)")
            }
        }
    }

    func testYourOwnExerciseReadsItsCues() {
        let spoken = HowToSpeech.lines(name: "Sled drag", guide: nil, template: nil, cues: ["Lean back ", "  ", "Short steps."])
        XCTAssertEqual(spoken, ["Sled drag.", "Lean back.", "Short steps."])
    }

    func testNothingToSayMeansNoLines() {
        XCTAssertEqual(HowToSpeech.lines(name: "Sled drag", guide: nil, template: nil), [])
        XCTAssertEqual(HowToSpeech.lines(name: "Sled drag", guide: nil, template: nil, cues: [" "]), [])
    }
}
