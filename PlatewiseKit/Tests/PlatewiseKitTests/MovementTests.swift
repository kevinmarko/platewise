import XCTest
@testable import PlatewiseKit

final class MovementTests: XCTestCase {
    private let library = MovementLibrary.shared

    func testEveryTemplateDecodesAndMappingIsValid() {
        XCTAssertFalse(library.templates.isEmpty)
        let ids = Set(Library.builtIn.map(\.id))
        for (exercise, template) in library.map {
            XCTAssertTrue(ids.contains(exercise), "unknown exercise \(exercise)")
            XCTAssertNotNil(library.templates[template], "missing template \(template)")
        }
        let used = Set(library.map.values)
        for (name, template) in library.templates {
            XCTAssertTrue(used.contains(name), "unused template \(name)")
            XCTAssertTrue(template.view == "side" || template.view == "front", name)
            XCTAssertFalse(template.poses.isEmpty, name)
            XCTAssertNotNil(template.poses[0].torso, name)
        }
    }

    /// Lengths stay put, hands and feet reach their targets, and nothing leaves the frame.
    func testLoopsKeepLimbLengthsAndStayInFrame() {
        for (name, template) in library.templates {
            for i in 0...60 {
                let s = MovementSolver.skeleton(template, MovementSolver.pose(template, phase: Double(i) / 60))
                for (limb, upper, lower) in [(s.armN, FigureBone.upperArm, FigureBone.forearm), (s.armF, FigureBone.upperArm, FigureBone.forearm),
                                             (s.legN, FigureBone.thigh, FigureBone.shin), (s.legF, FigureBone.thigh, FigureBone.shin)] {
                    XCTAssertEqual((limb.joint - limb.root).length, upper, accuracy: upper * 0.01, name)
                    XCTAssertEqual((limb.end - limb.joint).length, lower, accuracy: lower * 0.01, name)
                    XCTAssertTrue(limb.reached, "\(name) cannot reach at \(i)/60")
                }
                XCTAssertEqual((s.mid - s.hip).length, FigureBone.halfTorso, accuracy: 0.15, name)
                XCTAssertEqual((s.shoulder - s.mid).length, FigureBone.halfTorso, accuracy: 0.15, name)
                for p in s.joints {
                    XCTAssertTrue((0...160).contains(p.x) && (0...130).contains(p.y), "\(name) leaves the frame: \(p.x), \(p.y)")
                }
            }
        }
    }

    /// These move straight toward or away from the viewer, with the other end of the movement to the
    /// side, so neither view can show them without bending the arms or moving the anchor. Text only.
    /// Cardio has no drawings yet.
    func testOnlyTheExercisesThatCannotBeShownHaveNoDrawing() {
        let undrawn = Set(Library.builtIn.filter { !$0.isCardio }.map(\.id).filter { library.template(for: $0) == nil })
        XCTAssertEqual(undrawn, ["pallof-press", "band-pallof-press", "band-pull-apart", "machine-rear-delt-fly"])
    }

    func testBarPathStaysOverMidFoot() throws {
        for id in ["barbell-back-squat", "barbell-deadlift"] {
            let t = try XCTUnwrap(library.template(for: id))
            var xs: [Double] = []
            for i in 0...40 {
                let s = MovementSolver.skeleton(t, MovementSolver.pose(t, phase: Double(i) / 40))
                let bar = id == "barbell-deadlift" ? s.armN.end : MovementSolver.point(PropRef(j: "trap"), s)
                xs.append(bar.x)
                XCTAssertEqual(bar.x, s.legN.end.x + 4, accuracy: 1.5, id)
            }
            XCTAssertLessThan(xs.max()! - xs.min()!, 1.0, id)
        }
    }

    func testMuscleMapCoversEveryMuscle() {
        let drawn = Set((MuscleDrawing.regions(isFront: true) + MuscleDrawing.regions(isFront: false)).map(\.muscle))
        XCTAssertEqual(drawn, Set(Muscle.allCases))
    }
}
