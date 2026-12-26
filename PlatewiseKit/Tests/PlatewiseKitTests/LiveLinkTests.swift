import XCTest
@testable import PlatewiseKit

/// Two real AppModels with a bad connection between them.
@MainActor private final class Pair {
    struct Rng: RandomNumberGenerator { var s: UInt64; mutating func next() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) } }
    @MainActor final class Side {
        let me: LiveDevice, url = FileManager.default.temporaryDirectory.appendingPathComponent("live-" + uid())
        var model: AppModel, link: LiveLink, events: [String] = []
        init(_ me: LiveDevice) {
            self.me = me; model = AppModel(storage: Storage(root: url), source: me == .watch ? "watch" : nil)
            var p = Profile(); p.equipment = Equipment.allCases; model.saveProfile(p); link = LiveLink(model: model, me: me)
        }
    }
    let phone = Side(.phone), watch = Side(.watch)
    /// Counts on the Watch, as WatchServices does. nil: zones are off.
    var zones: HeartZoneRecorder?
    /// The iPhone app is from before zones: it drops what it does not know.
    var oldPhone = false
    /// Apple Health, as the two apps use it. The Watch records only while it follows.
    var health: [String] = [], waiting: [String] = [], recording: String?, watchMaySave = true
    var online = true, loss = 0.0, repeats = 0.0, shuffled = false, oldWatch = false
    private var wire: [(to: LiveDevice, data: Data)] = [], queued: [String: (to: LiveDevice, data: Data)] = [:], rng: Rng
    init(seed: UInt64 = 1) { rng = Rng(s: seed); hook(phone); hook(watch) }
    func side(_ d: LiveDevice) -> Side { d == .phone ? phone : watch }
    func other(_ d: LiveDevice) -> Side { d == .phone ? watch : phone }

    private func hook(_ s: Side) {
        s.model.onWorkoutChange = { [unowned self, unowned s] _, _ in s.link.localChange(); if s.me == .watch { self.record() } }
        s.link.send = { [unowned self, unowned s] m, how in
            let to = self.other(s.me).me, data = try! JSONEncoder().encode(m), key = "\(to)" + m.key
            if self.online && how != .queued { self.wire.append((to, data)) } else if how != .ifReachable { self.queued[key] = (to, data) }
        }
        if s.me == .phone {
            s.model.onFinish = { [unowned self] x in self.waiting.append(x.id); self.phoneHealth() }
            s.link.onHealth = { [unowned self] in self.phoneHealth() }
        } else {
            s.link.onHealth = { [unowned self] in self.record() }
            s.link.onRemote = { [unowned self] e in if case .shown = e { self.record() } else { self.record() } }
        }
        s.link.start()
    }
    private func phoneHealth() { for id in waiting where phone.link.keeper(id) != .watch { waiting.removeAll { $0 == id }; if phone.link.keeper(id) == .phone { health.append(id + " phone") } } }
    /// WatchServices' rules in short.
    private func record() {
        let now = watch.model.active?.id
        if let r = recording, r != now {
            recording = nil
            guard watch.model.session(r) != nil else { return }
            let ok = watchMaySave && watch.link.mayKeepHealth(r)
            if ok { health.append(r + " watch") }
            watch.link.healthResult(r, saved: ok)
        }
        if recording == nil, let now, watch.link.here { recording = now; watch.link.claimHealth(now) }
        for id in watch.link.owedHealth where id != recording { watch.link.healthResult(id, saved: false) }
    }
    func open(_ d: LiveDevice) { side(d).link.here = true; side(d).link.hello(); if d == .watch { record() } }
    func relaunch(_ d: LiveDevice) {
        let s = side(d), on = s.link.here
        s.model = AppModel(storage: Storage(root: s.url), source: d == .watch ? "watch" : nil); s.link = LiveLink(model: s.model, me: d)
        if d == .watch && zones != nil { zones = HeartZoneRecorder(model: s.model) }
        if d == .watch { recording = nil } // the Health session is lost too: the harshest case
        hook(s); if on { open(d) }
    }
    func connect() { online = true; for q in queued.values { wire.append(q) }; queued = [:]; phone.link.hello(); watch.link.hello() }
    /// Delivers until the line is quiet.
    func run() {
        var n = 0
        while !wire.isEmpty {
            n += 1; XCTAssertLessThan(n, 5000, "the two never stop talking"); if n >= 5000 { return }
            let m = wire.remove(at: shuffled ? Int.random(in: 0..<wire.count, using: &rng) : 0)
            guard online else { continue }
            if Double.random(in: 0..<1, using: &rng) < loss { continue }
            if Double.random(in: 0..<1, using: &rng) < repeats { wire.append(m) }
            if m.to == .watch && oldWatch { continue }
            let data = oldPhone ? Self.without(["heartZones", "zones"], m.data) : m.data
            side(m.to).link.receive(try! JSONDecoder().decode(LiveMessage.self, from: data))
        }
    }
    private static func without(_ keys: Set<String>, _ data: Data) -> Data {
        func clean(_ x: Any) -> Any {
            if let d = x as? [String: Any] { return d.filter { !keys.contains($0.key) }.mapValues(clean) }
            return (x as? [Any])?.map(clean) ?? x
        }
        return try! JSONSerialization.data(withJSONObject: clean(try! JSONSerialization.jsonObject(with: data)))
    }
    /// Readings every five seconds, counted from the start of the workout. The first call turns zones on.
    func beat(_ seconds: ClosedRange<Int>, bpm: Int = 150) {
        if zones == nil { watch.model.updateProfile { $0.heartMax = HeartMax(own: 200) }; zones = HeartZoneRecorder(model: watch.model) }
        guard let s = watch.model.active else { return }
        for n in stride(from: seconds.lowerBound, through: seconds.upperBound, by: 5) { zones!.add(bpm, at: (s.startedAt + Double(n) * 1000).date) }
    }
    func cut() { run(); online = false }
    func start(_ d: LiveDevice = .phone, _ ids: [String] = ["barbell-bench-press", "dumbbell-curl"]) {
        let m = side(d).model; m.startEmpty(); m.addToWorkout(ids.compactMap { m.exercise($0) }); run()
    }
    @discardableResult func log(_ d: LiveDevice, kg: Double = 60, reps: Int = 8) -> LoggedSet? {
        let m = side(d).model; guard let s = m.active, let e = WorkoutLogic.nextUp(s), let x = WorkoutLogic.currentSet(e) else { return nil }
        return m.logSet(e.id, x.id, weightKg: kg, reps: reps)
    }
    func plain(_ s: Session?) -> Session? { var s = s; s?.review = nil; return s }
    func same(_ line: UInt = #line) {
        XCTAssertEqual(phone.model.active, watch.model.active, line: line); XCTAssertEqual(phone.model.rest, watch.model.rest, line: line)
        XCTAssertEqual(phone.model.sessions.map(plain), watch.model.sessions.map(plain), line: line)
    }
}

final class LiveLinkTests: XCTestCase {
    private func run(_ body: @MainActor () throws -> Void) rethrows { try MainActor.assumeIsolated { try body() } }

    func testEitherSideLogsUndoesAndRests() { run {
        for owner in [LiveDevice.phone, .watch] {
            let p = Pair(), a = owner, b: LiveDevice = owner == .phone ? .watch : .phone
            p.start(a); p.same(); XCTAssertEqual(p.side(b).model.active?.exercises.count, 2)
            p.log(a); p.run(); p.same(); XCTAssertEqual(p.side(b).model.loggedSets, 1); XCTAssertNotNil(p.side(b).model.rest)
            let l = p.log(b, kg: 70)!; p.run(); p.same(); XCTAssertEqual(p.side(a).model.active!.exercises[0].sets.map(\.weightKg), [60, 70, 70])
            p.side(b).model.addRest(15); p.run(); p.same(); p.side(b).model.skipRest(); p.run(); p.same(); XCTAssertNil(p.side(a).model.rest)
            XCTAssertTrue(p.side(b).model.undo(l)); p.run(); p.same(); XCTAssertEqual(p.side(a).model.loggedSets, 1)
            let e = p.side(b).model.active!.exercises[0]
            p.side(b).model.unlogSet(e.id, e.sets[0].id); p.run(); p.same(); XCTAssertEqual(p.side(a).model.loggedSets, 0)
            p.log(a); p.run(); p.side(b).model.finishWorkout(fatigue: 3); p.run(); p.same()
            XCTAssertEqual(p.side(a).model.sessions.first?.fatigue, 3); XCTAssertNil(p.side(a).model.active)
            p.start(b); p.side(a).model.discardWorkout(); p.run(); p.same(); XCTAssertNil(p.side(b).model.active)
        }
    } }
    func testBothLogTheSameSetApart() { run {
        let p = Pair(); p.start(); p.cut()
        p.log(.phone, kg: 60, reps: 8); let l = p.log(.watch, kg: 65, reps: 6)!
        p.log(.watch, kg: 65, reps: 5)
        p.connect(); p.run(); p.same()
        let sets = p.phone.model.active!.exercises[0].sets
        XCTAssertEqual(sets.map(\.done), [true, true, false]); XCTAssertEqual(sets[0].reps, 8, "the owner's numbers stay"); XCTAssertEqual(sets[1].reps, 5)
        XCTAssertFalse(p.watch.model.undo(l), "that logging is gone"); XCTAssertEqual(p.watch.model.loggedSets, 2)
    } }
    func testUndoOnlyTouchesWhatItSaw() { run {
        let p = Pair(); p.start(); p.log(.phone); p.run(); p.cut()
        let e = p.phone.model.active!.exercises[0], x = e.sets[0]
        p.watch.model.unlogSet(e.id, x.id)
        p.phone.model.unlogSet(e.id, x.id); usleep(3000); p.phone.model.logSet(e.id, x.id, weightKg: 80, reps: 3)
        p.connect(); p.run(); p.same(); XCTAssertEqual(p.phone.model.active!.exercises[0].sets[0].weightKg, 80); XCTAssertEqual(p.phone.model.loggedSets, 1)
    } }
    func testRemovingKeepsUnseenSets() { run {
        let p = Pair(); p.start(); p.cut(); p.log(.phone); let e = p.watch.model.active!.exercises[0]
        p.watch.model.removeFromWorkout(e.id); p.connect(); p.run(); p.same()
        XCTAssertEqual(p.phone.model.active!.exercises.map(\.sets.count), [1, 3]); XCTAssertEqual(p.phone.model.loggedSets, 1)
    } }
    func testFinishWhileTheOtherIsOffline() { run {
        for (owner, ender) in [(LiveDevice.phone, LiveDevice.phone), (.phone, .watch), (.watch, .phone), (.watch, .watch)] {
            let p = Pair(), late: LiveDevice = ender == .phone ? .watch : .phone
            p.start(owner); p.log(owner); p.cut()
            p.side(ender).model.finishWorkout(note: "x")
            p.log(late, reps: 5); p.log(late, reps: 4)
            p.relaunch(owner); p.relaunch(late)
            p.connect(); p.run(); p.same()
            XCTAssertNil(p.phone.model.active); XCTAssertEqual(p.phone.model.sessions.count, 1)
            XCTAssertEqual(p.phone.model.sessions[0].exercises.flatMap(\.sets).filter(\.done).map(\.reps), [8, 5, 4], "\(owner) \(ender)")
            XCTAssertEqual(p.phone.model.sessions[0].note, "x"); XCTAssertNotNil(p.phone.model.sessions[0].review)
        }
    } }
    func testFinishBeatsDiscardAndDiscardNeedsToHaveSeenAll() { run {
        for owner in [LiveDevice.phone, .watch] { for discarder in [LiveDevice.phone, .watch] {
            let other: LiveDevice = discarder == .phone ? .watch : .phone
            var p = Pair(); p.start(owner); p.log(owner); p.cut()
            p.side(discarder).model.discardWorkout(); p.side(other).model.finishWorkout(); p.connect(); p.run(); p.same(); XCTAssertEqual(p.phone.model.sessions.count, 1)
            p = Pair(); p.start(owner); p.log(owner); p.cut()
            p.side(discarder).model.discardWorkout(); p.log(other); p.connect(); p.run(); p.same(); XCTAssertEqual(p.phone.model.loggedSets, 2)
            p = Pair(); p.start(owner); p.log(owner); p.cut()
            p.side(discarder).model.discardWorkout(); p.side(other).model.skipRest(); p.connect(); p.run(); p.same(); XCTAssertNil(p.phone.model.active); XCTAssertEqual(p.phone.model.sessions, [])
        } }
    } }
    func testTwoWorkoutsStartedApart() { run {
        let p = Pair(); p.online = false; p.start(.phone); p.start(.watch); p.log(.phone); p.log(.watch, reps: 3)
        p.connect(); p.run(); XCTAssertNotEqual(p.phone.model.active?.id, p.watch.model.active?.id)
        p.phone.model.finishWorkout(); p.run(); XCTAssertEqual(p.phone.model.active?.id, p.watch.model.active?.id)
        p.phone.model.finishWorkout(); p.run(); p.same(); XCTAssertEqual(p.phone.model.sessions.count, 2); XCTAssertNil(p.watch.model.active)
    } }
    func testCrashBetweenTheTwoFiles() { run {
        for owner in [LiveDevice.phone, .watch] {
            let p = Pair(); p.start(owner)
            // AppModel saved a set but the link did not hear of it.
            p.watch.model.onWorkoutChange = nil; p.log(.watch); p.relaunch(.watch); p.connect(); p.run(); p.same(); XCTAssertEqual(p.phone.model.loggedSets, 1)
            // AppModel took in a set from the other side but the link's file is older.
            let file = p.watch.url.appendingPathComponent("live.json"), old = try! Data(contentsOf: file)
            p.log(.phone); p.run(); try! old.write(to: file); p.relaunch(.watch); p.connect(); p.run(); p.same(); XCTAssertEqual(p.phone.model.loggedSets, 2)
            // The link's file is lost.
            try! FileManager.default.removeItem(at: file); p.relaunch(.watch); p.connect(); p.run()
            p.log(.phone); p.run(); p.log(.watch); p.connect(); p.run()
            XCTAssertEqual(p.phone.model.loggedSets, 4, "\(owner)")
        }
    } }
    func testOwnerLosesItsData() { run {
        let p = Pair(); p.start(.watch); p.log(.watch); p.cut()
        try! FileManager.default.removeItem(at: p.watch.url); p.relaunch(.watch); var q = Profile(); q.equipment = Equipment.allCases; p.watch.model.saveProfile(q)
        p.log(.phone); p.connect(); p.run(); p.same(); XCTAssertEqual(p.watch.model.loggedSets, 2)
        p.phone.model.finishWorkout(); p.run(); p.same(); XCTAssertEqual(p.health.count, 1)
    } }
    func testOldVersionAndNoWatch() { run {
        let p = Pair(); p.oldWatch = true; p.start(); p.watch.model.startEmpty(); p.log(.phone); p.run()
        XCTAssertNotNil(p.phone.model.finishWorkout()); XCTAssertNotNil(p.watch.model.active); XCTAssertEqual(p.health.count, 1); XCTAssertFalse(p.phone.link.peerHere)
        let n = Pair(); n.online = false; for _ in 0..<30 { n.phone.model.startEmpty(); n.phone.model.finishWorkout() }
        XCTAssertEqual(n.health.count, 30)
    } }
    func testHistoryEditsAndDeletesStay() { run {
        for owner in [LiveDevice.phone, .watch] {
            let p = Pair(); p.start(owner); p.log(owner); p.cut(); p.phone.model.finishWorkout(); let id = p.phone.model.sessions[0].id
            p.phone.model.updateFinished(id) { $0.exercises[0].sets[0].reps = 99 }
            p.watch.model.finishWorkout(); p.connect(); p.run()
            XCTAssertEqual(p.phone.model.sessions.map { $0.exercises[0].sets.map(\.reps) }, [[99]])
            p.phone.model.deleteFinished(id); p.relaunch(.watch); p.connect(); p.run(); XCTAssertEqual(p.phone.model.sessions, [])
        }
    } }
    func testARestoredBackupDoesNotStartAnEndlessExchange() { run {
        for owner in [LiveDevice.phone, .watch] {
            let p = Pair(); p.start(owner); p.log(owner); p.run()
            let backup = try! p.side(owner).model.exportBackup()
            p.side(owner).model.finishWorkout(); p.run()
            _ = try! p.side(owner).model.importBackup(backup); p.side(owner).link.localChange(); p.run()
        }
    } }
    func testCustomExerciseTravels() { run {
        let p = Pair(); p.start(); p.phone.model.saveCustomExercise(Exercise(id: "mine", name: "Mine", pattern: .core, primary: [.core], equipment: [.bodyweight], loading: .bodyweight, compound: false))
        p.phone.model.addToWorkout([p.phone.model.exercise("mine")!]); p.run(); XCTAssertEqual(p.watch.model.name("mine"), "Mine")
    } }
    func testPresenceAndHeart() { run {
        let p = Pair(); var bpm = 0; p.start(); p.phone.link.onHeart = { _, b in bpm = b }
        p.watch.link.sendHeart(99); p.run(); XCTAssertEqual(bpm, 0, "nobody is looking")
        p.open(.phone); p.open(.watch); p.run(); XCTAssertTrue(p.phone.link.peerHere); p.watch.link.sendHeart(120); p.run(); XCTAssertEqual(bpm, 120)
        p.watch.link.here = false; p.run(); XCTAssertFalse(p.phone.link.peerHere)
    } }

    // MARK: Heart rate zones
    /// A workout that began `ago` seconds ago, on both devices.
    @MainActor private func older(_ p: Pair, _ owner: LiveDevice, ago: Double) {
        let m = p.side(owner).model
        m.liveShow(Session(name: "Workout", startedAt: nowMs() - ago * 1000, source: owner == .watch ? "watch" : nil), rest: nil, exercises: [])
        m.addToWorkout([m.exercise("barbell-bench-press")!]); p.run(); p.open(.watch); p.run()
    }
    func testZonesReachBothWhoeverOwnsOrEnds() { run {
        for owner in [LiveDevice.phone, .watch] { for ender in [LiveDevice.phone, .watch] { for offline in [false, true] { for relaunch in [false, true] {
            let what = "\(owner) \(ender) offline \(offline) relaunch \(relaunch)"
            let p = Pair(); older(p, owner, ago: 300); p.log(owner); p.run(); p.beat(0...60); p.beat(200...230, bpm: 185)
            if offline { p.cut() }
            p.side(ender).model.finishWorkout(); if relaunch { p.relaunch(.watch); p.relaunch(.phone) }
            p.run(); p.connect(); p.run(); p.connect(); p.run(); p.same()
            XCTAssertEqual(p.phone.model.sessions.count, 1, what); XCTAssertEqual(p.phone.model.sessions[0].heartZones?.seconds, [0, 0, 60, 0, 30], what)
            XCTAssertNotNil(p.phone.model.sessions[0].review); XCTAssertEqual(p.health.count, 1, what)
            XCTAssertTrue(p.watch.link.records.allSatisfy { $0.queue.isEmpty && $0.doc == nil }, "settled, \(what)"); XCTAssertTrue(p.phone.link.records.allSatisfy { $0.doc == nil }, what)
        } } } }
    } }
    /// The iPhone finished long before the Watch heard of it: what the Watch counted since does not belong to the workout.
    func testZonesStopAtTheRealEnd() { run {
        for owner in [LiveDevice.phone, .watch] { for watchEndsToo in [false, true] {
            let p = Pair(); older(p, owner, ago: 100); p.log(owner); p.run(); p.cut()
            p.phone.model.finishWorkout(); p.beat(0...200)
            if watchEndsToo { usleep(3000); p.watch.model.finishWorkout() }
            p.connect(); p.run(); p.connect(); p.run(); p.same()
            let s = p.phone.model.sessions[0], z = s.heartZones
            XCTAssertEqual(Double(z?.total ?? 0), (s.endedAt! - s.startedAt) / 1000, accuracy: 1, "\(owner) \(watchEndsToo)")
        } }
    } }
    func testZonesSurviveHistoryEditsAndDeletes() { run {
        for owner in [LiveDevice.phone, .watch] {
            var p = Pair(); older(p, owner, ago: 100); p.log(owner); p.run(); p.beat(0...60); p.cut()
            p.phone.model.finishWorkout(); let id = p.phone.model.sessions[0].id
            p.phone.model.updateFinished(id) { $0.exercises[0].sets[0].reps = 99; $0.note = "mine" }
            p.connect(); p.run(); p.connect(); p.run()
            XCTAssertEqual(p.phone.model.sessions[0].heartZones?.total, 60, "\(owner)"); XCTAssertEqual(p.phone.model.sessions[0].exercises[0].sets[0].reps, 99); XCTAssertEqual(p.phone.model.sessions[0].note, "mine")
            p = Pair(); older(p, owner, ago: 100); p.log(owner); p.run(); p.beat(0...60); p.cut()
            p.phone.model.finishWorkout(); p.phone.model.deleteFinished(p.phone.model.sessions[0].id); p.connect(); p.run(); p.connect(); p.run()
            XCTAssertEqual(p.phone.model.sessions, [], "\(owner)")
        }
    } }
    func testZonesWithAnOlderIPhoneApp() { run {
        for owner in [LiveDevice.phone, .watch] { for ender in [LiveDevice.phone, .watch] {
            let p = Pair(); p.oldPhone = true; older(p, owner, ago: 100); p.log(owner); p.run(); p.beat(0...60)
            p.side(ender).model.finishWorkout(); p.run(); p.connect(); p.run() // run() fails if the two never stop talking
            XCTAssertEqual(p.phone.model.sessions.count, 1); XCTAssertNil(p.phone.model.sessions[0].heartZones); XCTAssertEqual(p.watch.model.sessions[0].heartZones?.total, 60)
            XCTAssertTrue(p.watch.link.records.allSatisfy { $0.queue.isEmpty })
        } }
    } }
    func testNoZonesNeverReplaceZones() { run {
        for owner in [LiveDevice.phone, .watch] {
            let p = Pair(); older(p, owner, ago: 100); p.log(owner); p.run(); p.beat(0...60); p.cut(); p.watch.model.finishWorkout()
            // The Watch loses its count, and the iPhone, which never had one, finishes as well.
            try! FileManager.default.removeItem(at: p.watch.url.appendingPathComponent("heart.json")); p.relaunch(.watch); p.log(.phone); p.phone.model.finishWorkout()
            p.connect(); p.run(); p.connect(); p.run(); p.same(); XCTAssertEqual(p.phone.model.sessions[0].heartZones?.total, 60, "\(owner)")
        }
    } }
    func testZonesInAStorm() { run {
        for seed in 1...40 as ClosedRange<UInt64> {
            var rng = Pair.Rng(s: seed); let p = Pair(seed: seed); p.loss = 0.3; p.repeats = 0.3; p.shuffled = true
            let owner: LiveDevice = seed % 2 == 0 ? .phone : .watch
            older(p, owner, ago: 1000); while p.watch.model.active == nil { p.connect(); p.run() }
            p.log(owner)
            for n in 0..<40 {
                p.beat((n * 5)...(n * 5))
                switch Int.random(in: 0..<6, using: &rng) {
                case 0: p.online.toggle(); if p.online { p.connect() }
                case 1: p.relaunch(Bool.random(using: &rng) ? .phone : .watch)
                case 2: p.log(Bool.random(using: &rng) ? .phone : .watch)
                default: p.run()
                }
            }
            p.side(seed % 3 == 0 ? .watch : .phone).model.finishWorkout(); if seed % 5 == 0 { p.watch.model.finishWorkout() }
            p.loss = 0; for _ in 0..<3 { p.connect(); p.run() }
            p.same(); XCTAssertEqual(p.phone.model.sessions.count, 1); let total = p.phone.model.sessions[0].heartZones?.total ?? 0
            // Relaunches straight after each other may cost a few readings, never add any.
            XCTAssertLessThanOrEqual(total, 195, "seed \(seed)"); XCTAssertGreaterThan(total, 100, "seed \(seed)")
        }
    } }

    // MARK: Health
    func testHealthIsSavedOnce() { run {
        for owner in [LiveDevice.phone, .watch] { for ender in [LiveDevice.phone, .watch] { for offline in [false, true] { for allowed in [true, false] { for joins in [true, false] {
            let p = Pair(); p.watchMaySave = allowed; p.start(owner); if joins || owner == .watch { p.open(.watch) }; p.run(); p.log(owner); p.run()
            if offline { p.cut() }
            p.side(ender).model.finishWorkout(); p.run(); p.connect(); p.run(); p.connect(); p.run()
            let who = allowed && (joins || owner == .watch) ? "watch" : "phone"
            XCTAssertEqual(p.health.map { String($0.split(separator: " ")[1]) }, [who], "\(owner) \(ender) offline \(offline) allowed \(allowed) joins \(joins)")
        } } } } }
    } }
    func testHealthWhenTheWatchJoinsUnheard() { run {
        for ender in [LiveDevice.phone, .watch] {
            let p = Pair(); p.start(); p.cut(); p.open(.watch); p.log(.phone); p.side(ender).model.finishWorkout()
            p.connect(); p.run(); p.connect(); p.run(); XCTAssertEqual(p.health.count, 1); XCTAssertTrue(p.health[0].hasSuffix("phone")); XCTAssertEqual(p.phone.model.sessions.count, 1)
        }
    } }
    func testHealthWhenTheWatchDies() { run {
        for owner in [LiveDevice.phone, .watch] {
            let p = Pair(); p.start(owner); p.open(.watch); p.run(); p.log(.phone); p.cut(); p.phone.model.finishWorkout()
            XCTAssertEqual(p.health, [], "waits for the Watch"); p.recording = nil; p.relaunch(.watch); p.connect(); p.run(); p.connect(); p.run()
            XCTAssertEqual(p.health.count, 1)
        }
    } }

    // MARK: Pure parts
    func testDiffThenApplyIsExact() { run {
        var rng = Pair.Rng(s: 7); let pair = Pair(), m = pair.phone.model
        m.startEmpty(); m.addToWorkout(["barbell-bench-press", "dumbbell-curl", "leg-press"].compactMap { m.exercise($0) })
        for n in 0..<400 {
            let a = m.active!; for _ in 0..<Int.random(in: 1...4, using: &rng) { step(m, &rng) }
            var d = LiveDoc(session: a, restAt: 0); LiveMerge.apply(LiveMerge.diff(a, m.active!), to: &d); XCTAssertEqual(d.session, m.active, "round \(n)")
        }
    } }
    @MainActor private func step(_ m: AppModel, _ rng: inout Pair.Rng) {
        guard let s = m.active else { return }
        guard let e = s.exercises.randomElement(using: &rng) else { m.addToWorkout([m.exercise("push-up")!]); return }
        let x = e.sets.randomElement(using: &rng)
        switch Int.random(in: 0..<14, using: &rng) {
        case 0...4: if let x { m.logSet(e.id, x.id, weightKg: Double.random(in: 20...90, using: &rng).rounded(), reps: Int.random(in: 1...12, using: &rng)) }
        case 5: if let x { m.unlogSet(e.id, x.id) }
        case 6: if let x { m.updateSet(e.id, x.id) { $0.reps += 1; $0.pain = $0.pain == true ? nil : true } }
        case 7: m.addSet(e.id)
        case 8: m.addWarmup(e.id)
        case 9: if let x { m.removeSet(e.id, x.id) }
        case 10: m.setNote(e.id, "n\(Int.random(in: 0..<9, using: &rng))")
        case 11: if s.exercises.count < 5 { m.addToWorkout([m.exercise("leg-press")!]) } else { m.removeFromWorkout(e.id) }
        case 12: m.swapExercise(e.id, for: m.exercise(e.exerciseId == "barbell-row" ? "push-up" : "barbell-row")!)
        default: m.moveInWorkout(from: IndexSet(integer: 0), to: s.exercises.count); m.addRest(15)
        }
    }
    /// Random use on both sides over a terrible connection, with relaunches. Afterwards both must agree, and no logged set may be missing unless someone who saw it removed it.
    func testStorm() { run {
        var total = 0; defer { XCTAssertGreaterThan(total, 100) }
        for seed in 1...60 as ClosedRange<UInt64> {
            var rng = Pair.Rng(s: seed); let p = Pair(seed: seed); p.loss = 0.3; p.repeats = 0.3; p.shuffled = true
            let owner: LiveDevice = seed % 2 == 0 ? .phone : .watch
            p.start(owner); p.open(.watch)
            var logged = Set<String>(); let logsOnly = seed % 3 == 0
            for _ in 0..<60 {
                let d: LiveDevice = Bool.random(using: &rng) ? .phone : .watch
                switch Int.random(in: 0..<12, using: &rng) {
                case 0: p.online.toggle(); if p.online { p.connect() }
                case 1: p.relaunch(d)
                case 2...4: p.run()
                case 5: if logsOnly { p.side(d).model.active?.exercises.first.map { p.side(d).model.addSet($0.id) } } else { step(p.side(d).model, &rng) }
                default: if logsOnly { if let l = p.log(d) { logged.insert(l.setId) } } else { step(p.side(d).model, &rng) }
                }
            }
            if seed % 4 != 0 { p.side(.phone).model.finishWorkout() }
            if seed % 5 == 0 { p.side(.watch).model.finishWorkout() }
            p.loss = 0; for _ in 0..<3 { p.connect(); p.run() }
            if seed % 4 == 0 && seed % 5 != 0 { p.same() } else { p.same(); XCTAssertNil(p.phone.model.active) ; XCTAssertEqual(p.health.count, p.phone.model.sessions.count, "seed \(seed)") }
            let all = ([p.phone.model.active].compactMap { $0 } + p.phone.model.sessions).flatMap { $0.exercises.flatMap(\.sets) }
            XCTAssertEqual(Set(all.map(\.id)).count, all.count, "no doubles, seed \(seed)")
            if logsOnly { total += logged.count; XCTAssertTrue(logged.isSubset(of: Set(all.filter(\.done).map(\.id))), "seed \(seed)") }
        }
    } }

    func testUnlogStopsRestAndWipeKeepsNewerWorkouts() { run {
        let p = Pair(); p.start(); p.log(.phone); let e = p.phone.model.active!.exercises[0]
        XCTAssertNotNil(p.phone.model.rest); p.phone.model.unlogSet(e.id, e.sets[0].id); XCTAssertNil(p.phone.model.rest); XCTAssertEqual(p.phone.model.active!.exercises[0].sets[0].weightKg, 60)
        let m = p.watch.model; m.wipe(from: nowMs() + 1); XCTAssertNil(m.profile); XCTAssertNil(m.active)
        let n = Pair(); n.start(.watch); n.log(.watch); let s = n.watch.model.active; n.watch.model.wipe(from: s!.startedAt - 1)
        XCTAssertEqual(n.watch.model.active, s); XCTAssertNotNil(n.watch.model.profile)
        n.phone.link.ignoreBefore = nowMs() + 1; n.phone.model.deleteEverything(); n.phone.link.reset(); n.connect(); n.run(); XCTAssertNil(n.phone.model.active)
    } }
}
