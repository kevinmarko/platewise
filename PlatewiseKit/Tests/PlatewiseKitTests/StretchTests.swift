import XCTest
@testable import PlatewiseKit

final class StretchTests: XCTestCase {
    private let library = StretchLibrary.shared

    private func exercise(_ id: String) throws -> Exercise { try XCTUnwrap(Library.builtIn.first { $0.id == id }) }
    private func ids(_ steps: [StretchStep]) -> [String] { steps.map(\.id) }
    /// Every single muscle, a few mixes, and nothing at all.
    private var workouts: [[Muscle: Double]] {
        Muscle.allCases.map { [$0: 3] } + [
            [:],
            [.chest: 9, .shoulders: 6, .triceps: 6],
            [.quads: 12, .glutes: 9, .hamstrings: 6, .calves: 3],
            Dictionary(uniqueKeysWithValues: Muscle.allCases.map { ($0, 4) }),
        ]
    }

    func testLibraryIsCompleteAndShort() {
        XCTAssertTrue((20...36).contains(library.count), "\(library.count)")
        XCTAssertEqual(Set(library.map(\.id)).count, library.count)
        for s in library {
            XCTAssertFalse(s.name.isEmpty, s.id)
            XCTAssertFalse(s.muscles.isEmpty, s.id)
            XCTAssertEqual(Set(s.muscles).count, s.muscles.count, s.id)
            XCTAssertTrue((20...45).contains(s.seconds), s.id)
            XCTAssertTrue((1...2).contains(s.lines.count), s.id)
            for line in s.lines {
                XCTAssertLessThanOrEqual(line.count, 70, "\(s.id): \(line)")
                XCTAssertNil(line.range(of: #"\b(coach|plan|injur\w*|prevent\w*|heal\w*|therap\w*)\b"#,
                                        options: [.regularExpression, .caseInsensitive]), "\(s.id): \(line)")
            }
        }
    }

    func testEveryMuscleHasAWarmUpAndACoolDown() {
        for kind in StretchKind.allCases {
            for muscle in Muscle.allCases {
                XCTAssertTrue(library.contains { $0.kind == kind && $0.muscles.contains(muscle) }, "\(kind) \(muscle)")
            }
        }
    }

    /// A one-muscle workout gets a stretch for that muscle, even in the shortest sequence.
    func testSelectionReachesEveryMuscle() {
        for kind in StretchKind.allCases {
            for muscle in Muscle.allCases {
                for minutes in StretchPicker.lengths {
                    let steps = StretchPicker.sequence(kind, muscles: [muscle: 3], minutes: minutes)
                    XCTAssertTrue(steps.contains { $0.stretch.muscles.contains(muscle) }, "\(kind) \(muscle) \(minutes)")
                }
            }
        }
    }

    func testTotalTimeIsCloseToWhatWasChosen() {
        for kind in StretchKind.allCases {
            for muscles in workouts {
                for minutes in StretchPicker.lengths {
                    let total = StretchPicker.seconds(StretchPicker.sequence(kind, muscles: muscles, minutes: minutes))
                    XCTAssertLessThanOrEqual(abs(total - minutes * 60), 30, "\(kind) \(minutes) min gave \(total)s for \(muscles)")
                }
            }
        }
    }

    func testSameInputSameSequence() {
        let muscles: [Muscle: Double] = [.back: 6, .lats: 6, .biceps: 3]
        let first = ids(StretchPicker.sequence(.warmUp, muscles: muscles, minutes: 5))
        for _ in 0..<20 {
            // A fresh dictionary each time, so its order cannot matter.
            let again = Dictionary(uniqueKeysWithValues: muscles.shuffled().map { ($0.key, $0.value) })
            XCTAssertEqual(ids(StretchPicker.sequence(.warmUp, muscles: again, minutes: 5)), first)
        }
    }

    func testSequenceFitsTheWorkout() {
        let legs = StretchPicker.sequence(.coolDown, muscles: [.quads: 9, .hamstrings: 6, .calves: 3], minutes: 5)
        for muscle: Muscle in [.quads, .hamstrings, .calves] { XCTAssertTrue(legs.contains { $0.stretch.muscles.first == muscle }, "\(muscle)") }
        XCTAssertFalse(legs.contains { $0.stretch.muscles.first == .chest })
    }

    func testOnlyTheRightKindAndWarmUpsOpenWithAMarch() {
        for muscles in workouts {
            let warm = StretchPicker.sequence(.warmUp, muscles: muscles, minutes: 3)
            XCTAssertEqual(warm.first?.stretch.id, StretchPicker.opener)
            XCTAssertTrue(warm.allSatisfy { $0.stretch.kind == .warmUp })
            XCTAssertTrue(StretchPicker.sequence(.coolDown, muscles: muscles, minutes: 3).allSatisfy { $0.stretch.kind == .coolDown })
        }
    }

    func testPerSideStretchesGetBothSidesInOrder() {
        for kind in StretchKind.allCases {
            let steps = StretchPicker.sequence(kind, muscles: [:], minutes: 8)
            XCTAssertEqual(Set(ids(steps)).count, steps.count)
            for (i, step) in steps.enumerated() where step.stretch.perSide == true && step.side == .left {
                XCTAssertEqual(steps[i + 1].stretch, step.stretch)
                XCTAssertEqual(steps[i + 1].side, .right)
                XCTAssertLessThan(steps[i + 1].ready, step.ready)
            }
            for step in steps { XCTAssertEqual(step.side != nil, step.stretch.perSide == true, step.id) }
        }
    }

    func testMusclesCountMainInFullAndHelpersHalf() throws {
        let bench = try exercise("barbell-bench-press")
        let out = StretchPicker.muscles([(exercise: bench, sets: 4)])
        for m in bench.primary { XCTAssertEqual(out[m], 4) }
        for m in bench.secondary { XCTAssertEqual(out[m], 2) }
    }

    // MARK: Timer

    private func timer() throws -> StretchTimer {
        let march = try XCTUnwrap(library.first { $0.id == "march-in-place" })   // 6 + 40
        let swings = try XCTUnwrap(library.first { $0.id == "leg-swings" })      // 6 + 20, 4 + 20
        return StretchTimer(steps: StretchPicker.steps(for: march) + StretchPicker.steps(for: swings), now: 0)
    }

    func testPositionFollowsTheClock() throws {
        let t = try timer()
        XCTAssertEqual(t.total, 96)
        XCTAssertEqual(t.position(at: 0), .init(index: 0, gettingReady: true, left: 6))
        XCTAssertEqual(t.position(at: 6_000), .init(index: 0, gettingReady: false, left: 40))
        XCTAssertEqual(t.position(at: 46_000), .init(index: 1, gettingReady: true, left: 6))
        // Back from the background much later: straight to where it should be.
        XCTAssertEqual(t.position(at: 80_000), .init(index: 2, gettingReady: false, left: 16))
        XCTAssertNil(t.position(at: 96_000))
        XCTAssertNil(t.position(at: 3_600_000))
        XCTAssertEqual(t.elapsed(at: 3_600_000), 96)
    }

    func testPauseHoldsTheTime() throws {
        var t = try timer()
        t.pause(at: 10_000)
        t.pause(at: 20_000)
        XCTAssertTrue(t.isPaused)
        XCTAssertEqual(t.position(at: 500_000)?.left, 36)
        t.resume(at: 500_000)
        XCTAssertFalse(t.isPaused)
        XCTAssertEqual(t.position(at: 501_000)?.left, 35)
    }

    func testSkipAndBack() throws {
        var t = try timer()
        t.skip(at: 10_000)
        XCTAssertEqual(t.position(at: 10_000), .init(index: 1, gettingReady: true, left: 6))
        // Well into a step, back starts it again; straight away, it goes to the one before.
        t.back(at: 20_000)
        XCTAssertEqual(t.position(at: 20_000), .init(index: 1, gettingReady: true, left: 6))
        t.back(at: 21_000)
        XCTAssertEqual(t.position(at: 21_000), .init(index: 0, gettingReady: true, left: 6))
        t.back(at: 21_000)
        XCTAssertEqual(t.position(at: 21_000)?.index, 0)
        for _ in 0..<5 { t.skip(at: 22_000) }
        XCTAssertNil(t.position(at: 22_000))
        t.back(at: 30_000)
        XCTAssertEqual(t.position(at: 30_000)?.index, 2)
    }

    func testSkippingWhilePausedStaysPaused() throws {
        var t = try timer()
        t.pause(at: 8_000)
        t.skip(at: 9_000)
        XCTAssertEqual(t.position(at: 60_000), .init(index: 1, gettingReady: true, left: 6))
    }

    func testAnnouncements() throws {
        let t = try timer()
        XCTAssertTrue(t.announcement(t.position(at: 46_000), kind: .warmUp).hasPrefix("Get ready: Leg swings, left side."))
        XCTAssertEqual(t.announcement(t.position(at: 52_000), kind: .warmUp), "Start. Leg swings, left side, 20 seconds.")
        XCTAssertEqual(t.announcement(nil, kind: .coolDown), "Cool-down Done.")
    }
}
