import Foundation
import XCTest
@testable import PlatewiseKit

final class PlacesTests: XCTestCase {
    private let now: Millis = 1_700_000_000_000

    private func lb(_ v: Double) -> Double { toKg(v, .lb) }
    private func shown(_ kg: Double?) -> Double? { kg.map { fromKg($0, .lb) } }
    private func exercise(_ id: String) -> Exercise { Library.builtIn.first { $0.id == id }! }

    private func gymProfile() -> Profile {
        var p = Profile(); p.equipment = Equipment.allCases; p.experience = .intermediate; return p
    }
    /// A second place called Home, chosen, with these weights.
    private func home(dumbbells: [Double]? = nil, plates: [(Double, Int)]? = nil) -> Profile {
        var p = gymProfile()
        let id = p.addPlace()!.id
        p.changePlace(id) {
            $0.equipment = [.bodyweight, .barbell, .dumbbell, .bench]
            $0.dumbbellsKg = dumbbells.map { $0.map(self.lb) }
            $0.plates = plates.map { $0.map { PlatePairs(kg: self.lb($0.0), pairs: $0.1) } }
        }
        p.selectPlace(id)
        return p
    }
    private func target(_ id: String, lo: Int = 8, hi: Int = 12) -> RoutineExercise { RoutineExercise(exerciseId: id, sets: 3, repLo: lo, repHi: hi, rir: 2, restSec: 90) }
    /// One finished workout of one exercise, three sets alike.
    private func did(_ id: String, _ pounds: Double, _ reps: Int, daysAgo: Double = 2, rx: Prescription? = nil) -> Session {
        let start = now - daysAgo * dayMs
        let sets = (0..<3).map { _ in SetLog(weightKg: lb(pounds), reps: reps, rir: 2, done: true) }
        return Session(name: "Day", startedAt: start, endedAt: start + 3_600_000, exercises: [SessionExercise(exerciseId: id, target: Target(sets: 3, repLo: 8, repHi: 12, rir: 2, restSec: 90), prescription: rx, sets: sets)])
    }
    private func suggest(_ id: String, _ sessions: [Session], _ p: Profile) -> Prescription {
        Coach.prescribe(target(id), exercise: exercise(id), sessions: sessions, profile: p, now: now)
    }

    // MARK: Places

    func testSettingsFromBeforePlacesMakeOnePlace() throws {
        var old = gymProfile(); old.barKg = lb(35)
        let data = try JSONEncoder().encode(old)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("places"))
        let p = try JSONDecoder().decode(Profile.self, from: data)
        XCTAssertEqual(p.allPlaces.map(\.name), ["Gym"])
        XCTAssertEqual(p.currentPlace.equipment, Equipment.allCases)
        XCTAssertEqual(p.currentPlace.barKg, lb(35))
        XCTAssertNil(p.ownedDumbbellsKg); XCTAssertNil(p.ownedPlates)
        var bare = Profile(); bare.equipment = [.dumbbell]
        XCTAssertEqual(bare.currentPlace.name, "Home")
    }
    func testSwitchingMirrorsThePlaceAndKeepsEditsToTheOtherOne() {
        var p = gymProfile()
        let first = p.currentPlace.id
        let added = p.addPlace()!
        XCTAssertEqual(added.name, "Home")
        XCTAssertEqual(p.currentPlace.id, first, "adding does not move you")
        XCTAssertEqual(p.equipment, Equipment.allCases)
        p.selectPlace(added.id)
        XCTAssertEqual(p.equipment, [.bodyweight])
        // What existing screens do: write the profile fields directly.
        p.equipment = [.bodyweight, .dumbbell]; p.barKg = lb(15)
        XCTAssertEqual(p.currentPlace.equipment, [.bodyweight, .dumbbell])
        p.selectPlace(first)
        XCTAssertEqual(p.equipment, Equipment.allCases); XCTAssertEqual(p.barKg, lb(45))
        p.selectPlace(added.id)
        XCTAssertEqual(p.equipment, [.bodyweight, .dumbbell]); XCTAssertEqual(p.barKg, lb(15))
        p.selectPlace("no such place")
        XCTAssertEqual(p.currentPlace.id, added.id)
    }
    func testAtMostFiveAndNeverNone() {
        var p = gymProfile()
        for _ in 0..<4 { XCTAssertNotNil(p.addPlace()) }
        XCTAssertNil(p.addPlace())
        XCTAssertEqual(p.allPlaces.map(\.name), ["Gym", "Home", "Place 2", "Place 3", "Place 4"])
        XCTAssertEqual(Set(p.allPlaces.map(\.id)).count, 5)
        for x in p.allPlaces.dropFirst() { XCTAssertTrue(p.removePlace(x.id)) }
        XCTAssertFalse(p.removePlace(p.currentPlace.id))
        XCTAssertEqual(p.allPlaces.count, 1)
    }
    func testDeletingTheCurrentPlaceMovesToAnother() {
        var p = home(dumbbells: [20])
        XCTAssertTrue(p.removePlace(p.currentPlace.id))
        XCTAssertEqual(p.currentPlace.name, "Gym"); XCTAssertEqual(p.equipment, Equipment.allCases); XCTAssertNil(p.ownedDumbbellsKg)
    }
    func testEditingRules() {
        var p = gymProfile()
        let id = p.currentPlace.id
        p.changePlace(id) { $0.name = "  "; $0.plates = [PlatePairs(kg: self.lb(10), pairs: 1), PlatePairs(kg: self.lb(5), pairs: 0)] }
        XCTAssertEqual(p.currentPlace.name, "Gym", "a blank name keeps the old one")
        XCTAssertEqual(p.smallestPlateKg, lb(10), "the smallest listed plate that there is")
        p.changePlace(id) { $0.plates = []; $0.dumbbellsKg = [] }
        XCTAssertNil(p.ownedPlates); XCTAssertNil(p.ownedDumbbellsKg)
    }
    func testAppModelSavesPlacesAndBackupsCarryThem() throws { try MainActor.assumeIsolated {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pw-" + uid())
        let m = AppModel(storage: Storage(root: url))
        m.saveProfile(gymProfile())
        let h = try XCTUnwrap(m.addPlace(name: "Garage"))
        m.changePlace(h.id) { $0.dumbbellsKg = [self.lb(30), self.lb(10)] }
        m.selectPlace(h.id)
        XCTAssertEqual(m.profile?.equipment, [.bodyweight])
        XCTAssertTrue(m.findExercises("bench press").allSatisfy { $0.equipment.allSatisfy { $0 == .bodyweight } }, "search follows the current place")
        let again = AppModel(storage: Storage(root: url))
        XCTAssertEqual(again.places.map(\.name), ["Gym", "Garage"]); XCTAssertEqual(again.currentPlace?.name, "Garage")
        XCTAssertEqual(again.currentPlace?.dumbbellsKg, [lb(10), lb(30)])
        XCTAssertEqual(again.watchPayload()?.profile.ownedDumbbellsKg, [lb(10), lb(30)])
        let other = AppModel(storage: Storage(root: FileManager.default.temporaryDirectory.appendingPathComponent("pw-" + uid())))
        try other.importBackup(try m.exportBackup())
        XCTAssertEqual(other.places, m.places); XCTAssertEqual(other.currentPlace?.name, "Garage")
        m.deletePlace(h.id)
        XCTAssertEqual(m.places.map(\.name), ["Gym"])
    } }

    // MARK: Plates

    func testPlatesComeOnlyFromTheOnesThereAre() {
        let owned = [PlatePairs(kg: lb(45), pairs: 1), PlatePairs(kg: lb(25), pairs: 2), PlatePairs(kg: lb(10), pairs: 1)]
        func load(_ total: Double) -> ([Double], Double) {
            let r = platesPerSide(totalKg: lb(total), barKg: lb(45), unit: .lb, owned: owned); return (r.plates, r.leftover)
        }
        XCTAssertEqual(load(135).0, [45]); XCTAssertEqual(load(135).1, 0)
        XCTAssertEqual(load(145).0, [25, 25]); XCTAssertEqual(load(145).1, 0, "one pair of 45s: 25 and 25, not 45 and 5")
        XCTAssertEqual(load(225).0, [45, 25, 10]); XCTAssertEqual(load(225).1, 20)
        XCTAssertEqual(load(45).0, []); XCTAssertEqual(load(45).1, 0)
        // A greedy fill would take the 25 and be stuck.
        let r = platesPerSide(totalKg: lb(105), barKg: lb(45), unit: .lb, owned: [PlatePairs(kg: lb(25), pairs: 1), PlatePairs(kg: lb(15), pairs: 2)])
        XCTAssertEqual(r.plates, [15, 15]); XCTAssertEqual(r.leftover, 0)
        XCTAssertEqual(platesPerSide(totalKg: lb(135), barKg: lb(45), unit: .lb, owned: []).plates, [45], "an empty list is no list")
    }
    func testNeverMorePlatesOfASizeThanThereAre() {
        // Two pairs of 45s, four of 25s, one of 10s. 265 is 110 a side: not 45, 45, 10, 10, which needs two pairs of 10s.
        let owned = [PlatePairs(kg: lb(45), pairs: 2), PlatePairs(kg: lb(25), pairs: 4), PlatePairs(kg: lb(10), pairs: 1)]
        let r = platesPerSide(totalKg: lb(265), barKg: lb(45), unit: .lb, owned: owned)
        XCTAssertEqual(r.plates, [25, 25, 25, 25, 10]); XCTAssertEqual(r.leftover, 0)
        let pairs: [Double: Int] = [45: 2, 25: 4, 10: 1]
        for load in sideLoads(owned, .lb) {
            for (size, have) in pairs { XCTAssertLessThanOrEqual(load.plates.filter { $0 == size }.count, have, "\(load.total) a side") }
            XCTAssertEqual(load.plates.reduce(0, +), load.total, accuracy: 0.05)
        }
    }
    func testHalfKiloPlatesMixWithTheOnePointTwoFives() {
        // 22 a side: largest first takes 20, 1.25 and 0.5 and is stuck with 0.25 a side over.
        let r = platesPerSide(totalKg: 64, barKg: 20, unit: .kg, smallestKg: 0.5)
        XCTAssertEqual(r.plates, [20, 0.5, 0.5, 0.5, 0.5]); XCTAssertEqual(r.leftover, 0)
        // When largest first works it is kept: fewer plates.
        XCTAssertEqual(platesPerSide(totalKg: 63.5, barKg: 20, unit: .kg, smallestKg: 0.5).plates, [20, 1.25, 0.5])
        XCTAssertEqual(platesPerSide(totalKg: 62.5, barKg: 20, unit: .kg, smallestKg: 0.5).plates, [20, 1.25])
        // 2.75 a side needs one 1.25 with 0.5s, not the 2.5 that largest first takes.
        let mixed = platesPerSide(totalKg: 25.5, barKg: 20, unit: .kg, smallestKg: 0.5)
        XCTAssertEqual(mixed.plates, [1.25, 0.5, 0.5, 0.5]); XCTAssertEqual(mixed.leftover, 0)
        // 0.75 a side cannot be made by any plates: what is left over is still shown.
        let odd = platesPerSide(totalKg: 21.5, barKg: 20, unit: .kg, smallestKg: 0.5)
        XCTAssertEqual(odd.plates, [0.5]); XCTAssertEqual(odd.leftover, 0.5)
        // Suggested weights keep the plain fill, and without 0.5 kg plates nothing changes.
        let plain = platesPerSide(totalKg: 64, barKg: 20, unit: .kg, smallestKg: 0.5, largestFirstOnly: true)
        XCTAssertEqual(plain.plates, [20, 1.25, 0.5]); XCTAssertEqual(plain.leftover, 0.5)
        let coarse = platesPerSide(totalKg: 64, barKg: 20, unit: .kg, smallestKg: 1.25)
        XCTAssertEqual(coarse.plates, [20, 1.25]); XCTAssertEqual(coarse.leftover, 1.5)
    }
    func testKilogramPlates() {
        let owned = [PlatePairs(kg: 20, pairs: 2), PlatePairs(kg: 2.5, pairs: 1), PlatePairs(kg: 1.25, pairs: 1)]
        let r = platesPerSide(totalKg: 67.5, barKg: 20, unit: .kg, owned: owned)
        XCTAssertEqual(r.plates, [20, 2.5, 1.25]); XCTAssertEqual(r.leftover, 0)
    }
    func testBarbellGoesUpByWhatThereIs() {
        let p = home(plates: [(45, 1), (25, 1), (10, 1)])
        let rx = suggest("barbell-bench-press", [did("barbell-bench-press", 135, 12)], p)
        // 145 needs a 5. The next load there is: 25 + 45 is 185, 25 + 10 is 115, 45 + 10 is 155.
        XCTAssertEqual(shown(rx.weightKg), 135); XCTAssertEqual(rx.decision, .addReps)
        XCTAssertTrue(rx.reason.contains("the next you can load here is 155 lb"), rx.reason)
        let later = suggest("barbell-bench-press", [did("barbell-bench-press", 135, 16)], p)
        XCTAssertEqual(shown(later.weightKg), 155); XCTAssertEqual(later.decision, .addWeight)
        XCTAssertTrue(later.reason.contains("big step up"), later.reason)
    }
    func testBarbellAtTheMostThereIs() {
        let p = home(plates: [(45, 1)])
        let rx = suggest("barbell-bench-press", [did("barbell-bench-press", 135, 12)], p)
        XCTAssertEqual(shown(rx.weightKg), 135); XCTAssertEqual(rx.decision, .addReps)
        XCTAssertTrue(rx.reason.contains("heaviest you can load here"), rx.reason)
        XCTAssertEqual(rx.reps, [13, 13, 13])
    }
    func testWarmupsUseOnlyListedPlates() {
        let p = home(plates: [(45, 2), (25, 1)])
        let sets = Coach.warmupSets(workingKg: lb(225), exercise: exercise("barbell-back-squat"), profile: p)
        XCTAssertFalse(sets.isEmpty)
        for s in sets { XCTAssertEqual(platesPerSide(totalKg: s.weightKg, barKg: p.barKg, unit: .lb, owned: p.ownedPlates).leftover, 0, "\(fromKg(s.weightKg, .lb))") }
    }

    // MARK: Dumbbells

    func testNextDumbbellIsTheNextOneThere() {
        let p = home(dumbbells: [20, 25, 40])
        let rx = suggest("dumbbell-bench-press", [did("dumbbell-bench-press", 20, 12)], p)
        XCTAssertEqual(shown(rx.weightKg), 20); XCTAssertEqual(rx.decision, .addReps, "25% is a big jump, so reps come first")
        XCTAssertTrue(rx.reason.contains("25 lb per hand is a big jump"), rx.reason)
        let done = suggest("dumbbell-bench-press", [did("dumbbell-bench-press", 20, 15)], p)
        XCTAssertEqual(shown(done.weightKg), 25); XCTAssertEqual(done.decision, .addWeight)
    }
    func testAWideGapHoldsUntilItIsReasonable() {
        let p = home(dumbbells: [20, 30])
        let rx = suggest("dumbbell-bench-press", [did("dumbbell-bench-press", 20, 15)], p)
        XCTAssertEqual(shown(rx.weightKg), 20); XCTAssertEqual(rx.decision, .addReps)
        XCTAssertEqual(rx.reps, [16, 16, 16])
        XCTAssertTrue(rx.reason.contains("the next you can load here is 30 lb per hand, a big jump"), rx.reason)
        let far = suggest("dumbbell-bench-press", [did("dumbbell-bench-press", 20, 24)], p)
        XCTAssertEqual(shown(far.weightKg), 30); XCTAssertTrue(far.reason.contains("big step up"), far.reason)
    }
    func testAWeightThatIsNotHereGoesDownNotUp() {
        let p = home(dumbbells: [20, 30, 40])
        let rx = suggest("dumbbell-bench-press", [did("dumbbell-bench-press", 55, 8)], p)
        XCTAssertEqual(shown(rx.weightKg), 40); XCTAssertEqual(rx.decision, .hold)
        XCTAssertEqual(rx.reps, [12, 12, 12])
        XCTAssertTrue(rx.reason.contains("can’t load 55 lb per hand here"), rx.reason)
        XCTAssertEqual(shown(rx.heldBackKg), 55)
        let light = suggest("dumbbell-bench-press", [did("dumbbell-bench-press", 10, 8)], p)
        XCTAssertEqual(shown(light.weightKg), 20); XCTAssertTrue(light.reason.contains("lightest you can load here"), light.reason)
        XCTAssertNil(light.heldBackKg)
    }
    func testGoingBackToTheGymCarriesOnFromTheGymWeight() {
        let p = home(dumbbells: [20, 30, 40])
        let gymDay = did("dumbbell-bench-press", 55, 10, daysAgo: 9)
        let first = suggest("dumbbell-bench-press", [gymDay], p)
        let homeOne = did("dumbbell-bench-press", 40, 12, daysAgo: 6, rx: first)
        let second = suggest("dumbbell-bench-press", [homeOne, gymDay], p)
        XCTAssertEqual(shown(second.heldBackKg), 55, "still remembered after a second workout at home")
        let homeTwo = did("dumbbell-bench-press", 40, 13, daysAgo: 3, rx: second)
        var gym = p; gym.selectPlace(gym.allPlaces[0].id)
        let back = suggest("dumbbell-bench-press", [homeTwo, homeOne, gymDay], gym)
        XCTAssertEqual(shown(back.weightKg), 55); XCTAssertNil(back.heldBackKg)
        // Lifting more than suggested at home is real history.
        let more = did("dumbbell-bench-press", 60, 10, daysAgo: 1, rx: second)
        XCTAssertEqual(shown(suggest("dumbbell-bench-press", [more, gymDay], gym).weightKg), 60)
    }
    func testBacksOffToAWeightThatExists() {
        let p = home(dumbbells: [20, 30, 40])
        let old = did("dumbbell-bench-press", 40, 10, daysAgo: 40)
        let rx = suggest("dumbbell-bench-press", [old], p)
        XCTAssertEqual(shown(rx.weightKg), 30); XCTAssertEqual(rx.decision, .backOff)
        var deload = p; deload.deloadUntil = now + dayMs
        XCTAssertEqual(shown(suggest("dumbbell-bench-press", [did("dumbbell-bench-press", 40, 10)], deload).weightKg), 30)
    }
    func testSuggestionsOffStillNeverAsksForAWeightThatIsNotHere() {
        var p = home(dumbbells: [20, 30]); p.suggestWeights = false
        let rx = suggest("dumbbell-bench-press", [did("dumbbell-bench-press", 55, 10)], p)
        XCTAssertEqual(shown(rx.weightKg), 30)
        XCTAssertTrue(rx.reason.hasPrefix("Same as last time."), rx.reason)
        XCTAssertTrue(rx.reason.contains("You can’t load 55 lb per hand here, so use 30 lb per hand."), rx.reason)
    }
    func testEasingOffNeverGetsHeavier() {
        let p = home(dumbbells: [20, 30])
        var light = p; light.deloadUntil = now + dayMs
        let rx = suggest("dumbbell-bench-press", [did("dumbbell-bench-press", 10, 10)], light)
        XCTAssertEqual(rx.decision, .deload); XCTAssertNil(rx.weightKg)
        XCTAssertTrue(rx.reason.contains("The lightest you can load here is 20 lb per hand"), rx.reason)
    }
    func testSuggestionsOffAlsoRemembersTheGymWeight() {
        var p = home(dumbbells: [20, 30]); p.suggestWeights = false
        let gymDay = did("dumbbell-bench-press", 55, 10, daysAgo: 9)
        let first = suggest("dumbbell-bench-press", [gymDay], p)
        let homeOne = did("dumbbell-bench-press", 30, 10, daysAgo: 6, rx: first)
        let second = suggest("dumbbell-bench-press", [homeOne, gymDay], p)
        XCTAssertEqual(shown(second.heldBackKg), 55)
        var gym = p; gym.selectPlace(gym.allPlaces[0].id)
        let homeTwo = did("dumbbell-bench-press", 30, 10, daysAgo: 3, rx: second)
        XCTAssertEqual(shown(suggest("dumbbell-bench-press", [homeTwo, homeOne, gymDay], gym).weightKg), 55)
    }
    func testOtherEquipmentIsNotHeldToTheLists() {
        let p = home(dumbbells: [20], plates: [(45, 1)])
        for id in ["kettlebell-goblet-squat", "seated-cable-row", "ez-bar-curl"] {
            XCTAssertNil(Coach.ownedLoads(exercise(id), p), id)
        }
        XCTAssertNotNil(Coach.ownedLoads(exercise("goblet-squat"), p))
        XCTAssertNil(Coach.ownedLoads(exercise("dumbbell-bench-press"), gymProfile()))
    }
    func testAddedWarmupUsesADumbbellThatExists() throws { try MainActor.assumeIsolated {
        let m = AppModel(storage: Storage(root: FileManager.default.temporaryDirectory.appendingPathComponent("pw-" + uid())))
        m.saveProfile(home(dumbbells: [15, 40]))
        m.startEmpty()
        let id = m.addToWorkout([exercise("dumbbell-bench-press")])[0]
        let set = m.active!.exercises[0].sets[0]
        m.updateSet(id, set.id) { $0.weightKg = self.lb(40) }
        m.addWarmup(id)
        XCTAssertEqual(shown(m.active!.exercises[0].sets.first { $0.type == .warmup }?.weightKg), 15)
    } }
}
