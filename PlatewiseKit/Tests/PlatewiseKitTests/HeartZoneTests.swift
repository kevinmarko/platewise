import XCTest
@testable import PlatewiseKit

final class HeartZoneTests: XCTestCase {
    private func run(_ body: @MainActor () throws -> Void) rethrows { try MainActor.assumeIsolated { try body() } }
    @MainActor private func model(_ root: URL = FileManager.default.temporaryDirectory.appendingPathComponent("zones-" + uid()), max: Int? = 200) -> AppModel {
        let m = AppModel(storage: Storage(root: root), source: "watch")
        if m.profile == nil { var p = Profile(); p.equipment = Equipment.allCases; p.heartMax = max.map { HeartMax(own: $0) }; m.saveProfile(p) }
        return m
    }

    func testBoundaries() {
        func z(_ bpm: Int, _ max: Int = 200) -> Int? { HeartZone(bpm: bpm, max: max)?.rawValue }
        XCTAssertEqual([99, 100, 119, 120, 139, 140, 159, 160, 179, 180, 200, 230].map { z($0) }, [nil, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 5])
        XCTAssertNil(z(0)); XCTAssertNil(z(-5)); XCTAssertNil(z(120, 0))
        // 50 % of 185 is 92.5.
        XCTAssertNil(z(92, 185)); XCTAssertEqual(z(93, 185), 1)
        for max in HeartMax.limits { for bpm in 1...260 {
            let pct = Double(bpm) / Double(max) * 100, want = pct < 50 - 1e-9 ? 0 : min(5, Int((pct + 1e-9) / 10) - 4)
            XCTAssertEqual(z(bpm, max) ?? 0, want, "\(bpm) of \(max)")
        } }
    }
    func testWords() {
        XCTAssertEqual(HeartZone.three.label, "Zone 3, moderate")
        XCTAssertEqual(HeartZone.allCases.map { $0.rangeText(max: 185) }, ["93 to 110", "111 to 129", "130 to 147", "148 to 166", "167 and up"])
    }
    func testSpoken() {
        XCTAssertEqual(heartRateSpoken(142, max: nil), "Heart rate 142"); XCTAssertEqual(heartRateSpoken(142, max: 200), "Heart rate 142. Zone 3, moderate"); XCTAssertEqual(heartRateSpoken(80, max: 200), "Heart rate 80. Below zone 1")
        XCTAssertEqual([0, 1, 60, 125, 3600, 3725].map(spokenTime), ["0 seconds", "1 second", "1 minute", "2 minutes 5 seconds", "1 hour", "1 hour 2 minutes"])
    }
    func testMaximum() {
        XCTAssertNil(HeartMax().bpm); XCTAssertEqual(HeartMax(age: 40).bpm, 180); XCTAssertEqual(HeartMax(age: 40, own: 192).bpm, 192)
        XCTAssertNil(HeartMax(age: 0).bpm); XCTAssertNil(HeartMax(own: 20).bpm); XCTAssertNil(HeartMax(own: Int.max).bpm); XCTAssertNil(Profile().maxHeartRate)
    }
    func testCounting() {
        var t = HeartTally(id: "a", startedAt: 0, max: 200)
        for s in stride(from: 0, through: 60, by: 5) { t.add(150, at: Double(s) * 1000) }
        t.add(170, at: 65_000); t.add(80, at: 70_000); t.add(80, at: 75_000)
        let z = t.time(until: 100_000)!
        XCTAssertEqual(z.seconds, [0, 0, 65, 5, 0]); XCTAssertEqual(z.below, 5); XCTAssertEqual(z.total, 75); XCTAssertEqual(z[.four], 5)
        XCTAssertEqual(t.stretches.count, 3, "neighbours are joined")
    }
    func testGapsPausesRepeatsAndClock() {
        var t = HeartTally(id: "a", startedAt: 0, max: 200)
        t.add(150, at: 0); t.add(150, at: 10_000); t.add(150, at: 40_000)
        XCTAssertEqual(t.time(until: 1e9)?.total, 40, "exactly the longest gap")
        t.add(150, at: 70_001); XCTAssertEqual(t.time(until: 1e9)?.total, 40, "a longer one is left out")
        t.add(150, at: 75_001); XCTAssertEqual(t.time(until: 1e9)?.total, 45)
        XCTAssertFalse(t.add(190, at: 75_001)); XCTAssertFalse(t.add(190, at: 72_000)); t.add(150, at: 80_001)
        XCTAssertEqual(t.time(until: 1e9)?.seconds, [0, 0, 50, 0, 0], "a repeated or late reading changes nothing")
        t.pause(); t.add(150, at: 85_000); XCTAssertEqual(t.time(until: 1e9)?.total, 50); t.add(150, at: 90_000); XCTAssertEqual(t.time(until: 1e9)?.total, 55)
        // The clock goes back an hour.
        t.add(150, at: -3_600_000); t.add(150, at: -3_595_000); XCTAssertEqual(t.time(until: 1e9)?.total, 55, "before the start")
        XCTAssertFalse(t.add(0, at: 95_000)); XCTAssertFalse(t.add(900, at: 95_000)); XCTAssertFalse(t.add(100, at: .nan))
    }
    func testOnlyTimeInsideTheWorkout() {
        var t = HeartTally(id: "a", startedAt: 7_000, max: 200)
        for s in 0...10 { t.add(150, at: Double(s) * 5000) }
        XCTAssertEqual(t.time(until: 22_000)?.total, 15); XCTAssertNil(t.time(until: 7_000)); XCTAssertNil(HeartTally(id: "b", startedAt: 0, max: 200).time(until: 1e9))
    }

    func testRecorderSurvivesRelaunch() { run {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("zones-" + uid())
        var m = model(root), r = HeartZoneRecorder(model: m)
        let s = m.startEmpty(); m.addToWorkout([m.exercise("push-up")!]); func at(_ sec: Double) -> Date { (s.startedAt + sec * 1000).date }
        for n in 0...12 { r.add(150, at: at(Double(n) * 5)) } // saved at 0, 15, 30, 45 and 60
        r.add(150, at: at(64))
        m = model(root); r = HeartZoneRecorder(model: m)
        XCTAssertEqual(m.active?.id, s.id)
        r.add(150, at: at(70)); XCTAssertEqual(r.tallies[0].time(until: s.startedAt + 1e6)?.total, 70, "nothing lost, nothing twice")
        m = model(root); r = HeartZoneRecorder(model: m)
        r.add(150, at: at(600)); r.add(150, at: at(605)); r.pause()
        XCTAssertEqual(r.tallies.count, 1); XCTAssertEqual(r.tallies[0].time(until: s.startedAt + 1e6)?.total, 75, "the time away is not counted")
    } }
    func testRecorderIsQuiet() { run {
        let m = model(max: nil), r = HeartZoneRecorder(model: m)
        r.add(150, at: Date()); m.startEmpty(); r.add(150, at: Date()); XCTAssertEqual(r.tallies, [])
        XCTAssertNil(m.finishWorkout()?.heartZones); r.pause()
    } }
    func testKeepsAFewAndWipes() { run {
        let m = model(), r = HeartZoneRecorder(model: m)
        for _ in 0..<8 { let s = m.startEmpty(); r.add(150, at: s.startedAt.date); m.discardWorkout() }
        XCTAssertEqual(r.tallies.count, 5)
        usleep(3000); let cut = nowMs(); usleep(3000)
        let s = m.startEmpty(); r.add(150, at: s.startedAt.date); m.wipe(from: cut); r.wipe(from: cut)
        XCTAssertEqual(r.tallies.map(\.id), [s.id]); XCTAssertEqual(HeartZoneRecorder(model: m).tallies.map(\.id), [s.id])
    } }
    func testOldDataAndBackupsLoad() throws { try run {
        let zones = HeartZoneTime(max: 180, seconds: [1, 2, 3, 4, 5], below: 6)
        let m = model(); var s = Session(name: "x", startedAt: 1000, endedAt: 2000); s.heartZones = zones; m.restoreFinished(s)
        let file = try m.exportBackup(), other = model(max: nil); try other.importBackup(file)
        XCTAssertEqual(other.sessions.first?.heartZones, zones); XCTAssertEqual(other.profile?.maxHeartRate, 200)
        // The same file as an app without zones writes it.
        var json = try JSONSerialization.jsonObject(with: file) as! [String: Any], data = json["data"] as! [String: Any]
        data["profile"] = (data["profile"] as! [[String: Any]]).map { $0.filter { $0.key != "heartMax" } }
        data["sessions"] = (data["sessions"] as! [[String: Any]]).map { $0.filter { $0.key != "heartZones" } }
        json["data"] = data; try other.importBackup(JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(other.sessions.count, 1); XCTAssertNil(other.sessions[0].heartZones); XCTAssertNil(other.profile?.maxHeartRate)
    } }
    func testReceiveFillsButNeverReplaces() { run {
        let m = model(); var s = Session(name: "x", startedAt: 1000, endedAt: 2000); m.restoreFinished(s)
        s.name = "other"; s.heartZones = HeartZoneTime(max: 180, seconds: [1, 0, 0, 0, 0]); XCTAssertFalse(m.receive(s))
        XCTAssertEqual(m.sessions.map(\.name), ["x"]); XCTAssertEqual(m.sessions[0].heartZones?.total, 1)
        s.heartZones?.seconds[0] = 9; m.receive(s); s.heartZones = nil; m.receive(s); XCTAssertEqual(m.sessions[0].heartZones?.total, 1)
    } }

    // MARK: Older and newer apps
    /// The command as it was before zones.
    private enum OldOp: Codable, Equatable { case finish(endedAt: Millis, fatigue: Int?, note: String?), discard(seen: [String]) }
    func testMessagesWorkBothWays() throws {
        let new = LiveOp.finish(endedAt: 5, fatigue: 2, note: nil, zones: HeartZoneTime(max: 180, seconds: [1, 2, 3, 4, 5]))
        XCTAssertEqual(try JSONDecoder().decode(OldOp.self, from: JSONEncoder().encode(new)), .finish(endedAt: 5, fatigue: 2, note: nil))
        XCTAssertEqual(try JSONDecoder().decode(LiveOp.self, from: JSONEncoder().encode(OldOp.finish(endedAt: 5, fatigue: nil, note: "a"))), .finish(endedAt: 5, fatigue: nil, note: "a"))
        XCTAssertEqual(try JSONDecoder().decode(LiveOp.self, from: JSONEncoder().encode(new)), new)
    }
    func testFinishOnlyAddsZones() {
        var s = Session(name: "x", startedAt: 0, endedAt: 10, exercises: [SessionExercise(exerciseId: "push-up", sets: [SetLog(weightKg: 0, reps: 5, done: true, completedAt: 50)])], fatigue: 3)
        s.review = [ReviewNote(kind: .win, text: "a")]
        let z = HeartZoneTime(max: 180, seconds: [1, 0, 0, 0, 0]); var d = LiveDoc(session: s, restAt: 0), want = s; want.heartZones = z
        LiveMerge.apply([.finish(endedAt: 99, fatigue: nil, note: nil, zones: z)], to: &d); XCTAssertEqual(d.session, want)
        LiveMerge.apply([.finish(endedAt: 99, fatigue: nil, note: nil), .finish(endedAt: 99, fatigue: nil, note: nil, zones: HeartZoneTime(max: 180, seconds: []))], to: &d); XCTAssertEqual(d.session, want)
        d.discarded = true; LiveMerge.apply([.finish(endedAt: 99, fatigue: nil, note: nil, zones: z)], to: &d); XCTAssertTrue(d.discarded, "a deleted workout does not come back")
    }
}
