import Foundation

// One live workout on two devices.
//
// HOW IT WORKS
// - The device that starts a workout owns it until the end. After every change the owner sends a snapshot of the whole workout with a rising number (`rev`).
// - The other device follows. It applies its own changes at once, keeps them in a numbered queue on disk, and sends the whole queue until a snapshot
//   says how far the owner got (`ack`). So messages may be lost, repeated or arrive in any order: old snapshots and old commands are skipped by number.
// - What the follower shows is always the newest snapshot plus its own unconfirmed commands.
// - Screens know nothing about this. They call AppModel; LiveLink compares the workout before and after, and puts merged results back through AppModel.
//
// CONFLICT RULES
//  1. Both logged the same set: the owner's numbers stay. The set counts once.
//  2. A logged set beats an edit, a delete, or a new weight carried forward by a device that had not seen the log. A pain flag is always taken over.
//  3. Undo only undoes the logging that device saw. If the set was undone and logged again meanwhile, it stays logged.
//  4. Removing an exercise keeps sets in it that the other device logged unseen.
//  5. Other edits: field by field, the last one the owner receives counts. Rest timer: the latest change by the clock counts.
//  6. Finish beats discard. The first finish the owner receives counts; sets logged elsewhere before it was known are still added, and the end moves to the last of them.
//  7. Discard only counts if that device had seen every logged set. If not, the workout comes back.
//  8. The owner is gone: the follower can finish or discard by itself. Its queue waits for the owner, up to 14 days. An owner that lost its data hands the workout over ("gone").
//  9. Both started a workout while apart: these are two workouts. Each device finishes its own first, then the other's appears if it is still going.
// 10. Apple Health: exactly one device holds the right to save (`health`). The Watch has it for workouts started there and must ask for it, while the
//     workout is open, for workouts started on the iPhone. If it could not save, it gives the right back and the iPhone saves without heart rate.
//     The iPhone never saves while the Watch has the right. So an entry can come late or, at worst, be missing, but not twice.
// 11. Time in heart rate zones: only the Watch counts it, whoever owns the workout, and only once the workout is over. Its latest result replaces an earlier one
//     (the end may have moved); no result never replaces one. A Watch that follows sends it with a second `finish`, which changes nothing else.
// New things travel as optional fields of messages that exist already. A new kind of command would make an older app refuse the whole message.
// An app version without this feature ignores the messages, and both devices then work separately as before.

public enum LiveDevice: String, Codable, Sendable { case phone, watch }
/// Who saves the workout to Health; `done` means it is saved.
public enum HealthKeeper: String, Codable, Sendable { case phone, watch, done }
/// How hard to try: only if the other app is running; also queue it if not; queue it straight away.
public enum LiveDelivery: Sendable { case ifReachable, sure, queued }

struct LiveDoc: Codable, Equatable, Sendable {
    /// endedAt set means finished.
    var session: Session
    var rest: RestState?
    var restAt: Millis
    var discarded = false
    var closed: Bool { discarded || session.endedAt != nil }
    var done: Set<String> { LiveMerge.done(session) }
}
enum LiveOp: Codable, Equatable, Sendable {
    /// Carries the exercise too (without sets), so the set can be put back if the owner no longer has either.
    case log(entry: SessionExercise, set: SetLog, index: Int)
    case edit(entryId: String, before: SetLog, after: SetLog)
    case addSet(entryId: String, set: SetLog, index: Int)
    case removeSet(entryId: String, seen: SetLog)
    /// Note, target and so on; sets are left empty.
    case editEntry(SessionExercise)
    case addEntry(SessionExercise, index: Int)
    case removeEntry(id: String, seen: [String])
    case order([String])
    case rest(RestState?, at: Millis)
    case finish(endedAt: Millis, fatigue: Int?, note: String?, zones: HeartZoneTime? = nil)
    case discard(seen: [String])
    case health(HealthKeeper)
}
struct LiveCommand: Codable, Equatable, Sendable { var seq: Int, op: LiveOp }

struct LiveSnapshot: Codable, Sendable { var id: String, owner: LiveDevice, rev: Int, ack: Int, doc: LiveDoc, health: HealthKeeper, exercises: [Exercise], here: Bool }
struct LiveReport: Codable, Sendable { var id: String, rev: Int, commands: [LiveCommand], exercises: [Exercise], here: Bool }
public struct LiveMessage: Codable, Sendable {
    enum Body: Codable, Sendable {
        case snapshot(LiveSnapshot), report(LiveReport)
        /// `here`: the workout is on screen there. `ask`: please send what I may have missed.
        case hello(here: Bool, ask: Bool)
        /// The owner does not know this workout any more.
        case gone(String)
        case heart(String, Int)
    }
    var body: Body
    /// A newer message with the same key replaces a queued one.
    public var key: String {
        switch body {
        case .snapshot(let s): "s-" + s.id
        case .report(let r): "r-" + r.id
        case .hello: "hello"
        case .gone(let id): "g-" + id
        case .heart: "heart"
        }
    }
}

enum LiveMerge {
    static func done(_ s: Session) -> Set<String> { Set(s.exercises.flatMap(\.sets).filter(\.done).map(\.id)) }
    static func bare(_ e: SessionExercise) -> SessionExercise { var e = e; e.sets = []; return e }

    /// The commands that turn one state of a workout into another.
    static func diff(_ a: Session, _ b: Session) -> [LiveOp] {
        var out: [LiveOp] = [], ids = a.exercises.map(\.id)
        let before = Dictionary(a.exercises.map { ($0.id, $0) }, uniquingKeysWith: { x, _ in x }), after = Set(b.exercises.map(\.id))
        for e in a.exercises where !after.contains(e.id) { out.append(.removeEntry(id: e.id, seen: e.sets.filter(\.done).map(\.id))); ids.removeAll { $0 == e.id } }
        for (i, e) in b.exercises.enumerated() where before[e.id] == nil { out.append(.addEntry(e, index: i)); ids.insert(e.id, at: min(i, ids.count)) }
        if ids != b.exercises.map(\.id) { out.append(.order(b.exercises.map(\.id))) }
        for e in b.exercises {
            guard let was = before[e.id], was != e else { continue }
            if bare(was) != bare(e) { out.append(.editEntry(bare(e))) }
            for x in was.sets where !e.sets.contains(where: { $0.id == x.id }) { out.append(.removeSet(entryId: e.id, seen: x)) }
            for (i, x) in e.sets.enumerated() {
                let old = was.sets.first { $0.id == x.id }
                if old == x { continue }
                if x.done && old?.done != true { out.append(.log(entry: bare(e), set: x, index: i)) }
                else if let old { out.append(.edit(entryId: e.id, before: old, after: x)) }
                else { out.append(.addSet(entryId: e.id, set: x, index: i)) }
            }
        }
        return out
    }

    /// Applies one batch. A discarded workout comes back only if the batch holds a finish or a set that was not known (rules 6 and 7).
    static func apply(_ ops: [LiveOp], to doc: inout LiveDoc) {
        guard !ops.isEmpty else { return }
        var d = doc; d.discarded = false
        for op in ops { apply(op, to: &d) }
        let finished = doc.session.endedAt == nil && d.session.endedAt != nil
        if doc.discarded && !finished && d.done.isSubset(of: doc.done) { return }
        doc = d
    }
    private static func apply(_ op: LiveOp, to d: inout LiveDoc) {
        let was = d.session
        func entry(_ id: String) -> Int? { d.session.exercises.firstIndex { $0.id == id } }
        func find(_ entryId: String, _ setId: String) -> (Int, Int)? { entry(entryId).flatMap { e in d.session.exercises[e].sets.firstIndex { $0.id == setId }.map { (e, $0) } } }
        switch op {
        case .log(let stub, let set, let index):
            if entry(stub.id) == nil { d.session.exercises.append(bare(stub)) }
            guard let e = entry(stub.id) else { break }
            if let k = d.session.exercises[e].sets.firstIndex(where: { $0.id == set.id }) {
                let mine = d.session.exercises[e].sets[k]
                if mine.done { if set.pain == true { d.session.exercises[e].sets[k].pain = true }; break }
                d.session.exercises[e].sets[k] = set
                if set.pain == nil { d.session.exercises[e].sets[k].pain = mine.pain }
            } else { d.session.exercises[e].sets.insert(set, at: min(max(0, index), d.session.exercises[e].sets.count)) }
        case .edit(let entryId, let before, let after):
            guard let (e, k) = find(entryId, after.id) else { break }
            var x = d.session.exercises[e].sets[k]
            if before.pain != after.pain { x.pain = after.pain }
            let unseen = before.done ? x.done && x.completedAt != before.completedAt : x.done
            if !unseen {
                if before.type != after.type { x.type = after.type }
                if before.weightKg != after.weightKg { x.weightKg = after.weightKg }
                if before.reps != after.reps { x.reps = after.reps }
                if before.rir != after.rir { x.rir = after.rir }
                if before.distanceM != after.distanceM { x.distanceM = after.distanceM }
                if before.done && !after.done { x.done = false; x.completedAt = nil }
                else if x.done && before.completedAt != after.completedAt { x.completedAt = after.completedAt }
            }
            d.session.exercises[e].sets[k] = x
        case .addSet(let entryId, let set, let index):
            guard let e = entry(entryId), find(entryId, set.id) == nil else { break }
            d.session.exercises[e].sets.insert(set, at: min(max(0, index), d.session.exercises[e].sets.count))
        case .removeSet(let entryId, let seen):
            guard let (e, k) = find(entryId, seen.id) else { break }
            let x = d.session.exercises[e].sets[k]
            if x.done && (!seen.done || x.completedAt != seen.completedAt) { break }
            d.session.exercises[e].sets.remove(at: k)
        case .editEntry(let stub):
            guard let e = entry(stub.id) else { break }
            let sets = d.session.exercises[e].sets
            d.session.exercises[e] = stub; d.session.exercises[e].sets = sets
        case .addEntry(let e, let index):
            if entry(e.id) == nil { d.session.exercises.insert(e, at: min(max(0, index), d.session.exercises.count)) }
        case .removeEntry(let id, let seen):
            guard let e = entry(id) else { break }
            d.session.exercises[e].sets.removeAll { !$0.done || seen.contains($0.id) }
            if d.session.exercises[e].sets.isEmpty { d.session.exercises.remove(at: e) }
        case .order(let ids):
            // Exercises the sender did not know keep their place.
            var known = ids.compactMap { id in d.session.exercises.first { $0.id == id } }
            for i in d.session.exercises.indices where ids.contains(d.session.exercises[i].id) && !known.isEmpty { d.session.exercises[i] = known.removeFirst() }
        case .rest(let r, let at):
            if at >= d.restAt { d.rest = r; d.restAt = at }
        case .finish(let endedAt, let fatigue, let note, let zones):
            if d.session.endedAt == nil { d.session.endedAt = max(endedAt, d.session.startedAt) }
            if d.session.fatigue == nil { d.session.fatigue = fatigue }
            if d.session.note == nil { d.session.note = note }
            if let zones, !zones.isEmpty { d.session.heartZones = zones }
        case .discard(let seen):
            if d.session.endedAt == nil && d.done.isSubset(of: seen) { d.discarded = true; d.rest = nil }
        case .health: break // see LiveLink
        }
        if let end = d.session.endedAt {
            d.rest = nil
            var before = was; before.heartZones = d.session.heartZones
            guard d.session != before else { return }
            d.session.exercises = d.session.exercises.compactMap { e in var e = e; e.sets = e.sets.filter { $0.done || $0.pain == true }; return e.sets.isEmpty ? nil : e }
            d.session.endedAt = max(end, d.session.exercises.flatMap(\.sets).compactMap(\.completedAt).max() ?? end)
            d.session.review = nil // AppModel writes it again
        }
    }
}

/// What is kept on disk for each shared workout.
struct LiveRecord: Codable, Sendable {
    var id: String
    var owner: LiveDevice
    /// The state on this device. Dropped once both sides agree that the workout is over.
    var doc: LiveDoc?
    /// It was the workout in progress here.
    var shown = false
    var health: HealthKeeper
    /// Owner: number of the current snapshot. Follower: of the newest one received.
    var rev = 0
    /// Owner: last command applied, and what the follower has confirmed.
    var ack = 0, peerRev = 0
    /// The other device has had this workout on screen.
    var joined = false
    /// Follower: commands the owner has not confirmed.
    var queue: [LiveCommand] = []
    var nextSeq = 1
    /// Following Watch: the time in zones it last sent. An older iPhone app never shows it back, so this keeps it from being sent forever.
    var zonesSent: HeartZoneTime?
    var touched: Millis
    var closed: Bool { doc?.closed ?? true }

    mutating func add(_ op: LiveOp) { queue.append(LiveCommand(seq: nextSeq, op: op)); nextSeq += 1 }
}

public enum LiveEvent: Sendable {
    /// `new` is true when the workout has just appeared here.
    case shown(String, new: Bool)
    case finished(Session)
    case dropped(String)
}

/// Keeps the workout in AppModel in step with the other device. The app layer carries the messages and calls `localChange` from AppModel.onWorkoutChange.
@MainActor public final class LiveLink {
    public let me: LiveDevice
    public var send: (LiveMessage, LiveDelivery) -> Void = { _, _ in }
    /// The other device changed the workout; AppModel is already up to date.
    public var onRemote: (LiveEvent) -> Void = { _ in }
    /// `peerHere` may have changed.
    public var onPeer: () -> Void = {}
    /// The right to save to Health moved.
    public var onHealth: () -> Void = {}
    public var onHeart: (String, Int) -> Void = { _, _ in }
    /// Data from before "Delete everything" is not taken back.
    public var ignoreBefore: Millis = 0
    /// The workout is on screen on the other device.
    public private(set) var peerHere = false
    /// The workout is on screen here (iPhone: the app is in front).
    public var here = false { didSet { if here != oldValue { send(LiveMessage(body: .hello(here: here, ask: here)), .ifReachable) } } }

    private let model: AppModel
    private let file: URL
    private(set) var records: [LiveRecord]
    /// True while a change from the other device goes into AppModel.
    public private(set) var applying = false
    private static let keep: Millis = 14 * dayMs

    public init(model: AppModel, me: LiveDevice) {
        self.model = model; self.me = me
        file = model.storage.url("live")
        records = (model.storage.load([LiveRecord].self, from: file) ?? []).filter { nowMs() - $0.touched < Self.keep }
    }
    /// Call once the hooks are set. Picks up a change that was saved just before a crash.
    public func start() { localChange() }
    public func reset() { records = []; peerHere = false; onPeer() }

    // MARK: Out
    /// After any change made on this device.
    public func localChange() {
        guard !applying else { return }
        let now = nowMs(); var changed: [String] = []
        if let a = model.active {
            if let i = index(a.id) {
                if capture(i, a, now) { changed.append(a.id) }
            } else {
                let owner: LiveDevice = a.source == "watch" ? .watch : .phone
                var r = LiveRecord(id: a.id, owner: owner, doc: LiveDoc(session: a, rest: model.rest, restAt: now), shown: true, health: owner == .watch ? .watch : .phone, touched: now)
                if owner == me { r.rev = 1 } else {
                    // The record was lost. Offer everything logged here; the owner skips what it has.
                    for e in a.exercises { for (k, x) in e.sets.enumerated() where x.done { r.add(.log(entry: LiveMerge.bare(e), set: x, index: k)) } }
                }
                records.append(r); changed.append(a.id)
            }
        }
        for i in records.indices where records[i].shown && records[i].id != model.active?.id { end(i, now); changed.append(records[i].id) }
        if !changed.isEmpty { save(); for id in changed { post(id) } }
        adoptWaiting()
    }
    /// What the other device has not confirmed. Call when it comes in reach.
    public func resend(_ how: LiveDelivery = .sure) {
        for r in records where r.doc != nil && (r.owner == me ? r.peerRev < r.rev : !r.queue.isEmpty) { post(r.id, how) }
    }
    /// On screen again or just connected: ask for news and offer ours.
    public func hello() { send(LiveMessage(body: .hello(here: here, ask: true)), .ifReachable); resend() }
    public func sendHeart(_ bpm: Int) { if peerHere, let id = model.active?.id { send(LiveMessage(body: .heart(id, bpm)), .ifReachable) } }
    public func lostPeer() { setPeer(false) }

    // MARK: Health
    /// nil when the workout is not known here.
    public func keeper(_ id: String) -> HealthKeeper? { index(id).map { records[$0].health } }
    /// Watch: asks for the right to save. It counts once `mayKeepHealth` says so.
    public func claimHealth(_ id: String) {
        guard me == .watch, let i = index(id), records[i].owner != me, records[i].health == .phone, !records[i].closed, lastHealth(i) != .watch else { return }
        records[i].add(.health(.watch)); save(); post(id)
    }
    public func mayKeepHealth(_ id: String) -> Bool { keeper(id) == .watch }
    /// Watch: what became of the workout in Health.
    public func healthResult(_ id: String, saved: Bool) {
        guard let i = index(id) else { return }
        let result: HealthKeeper = saved ? .done : .phone
        if records[i].owner == me {
            guard records[i].health == .watch else { return }
            records[i].health = result; records[i].rev += 1
        } else {
            guard records[i].health == .watch || lastHealth(i) == .watch, lastHealth(i) != .done, lastHealth(i) != .phone else { return }
            records[i].add(.health(result))
        }
        save(); post(id)
    }
    /// Watch: finished workouts it still owes an answer for.
    public var owedHealth: [String] { records.indices.filter { records[$0].closed && records[$0].doc?.discarded != true && records[$0].health == .watch && lastHealth($0) != .done && lastHealth($0) != .phone }.map { records[$0].id } }
    private func lastHealth(_ i: Int) -> HealthKeeper? {
        for c in records[i].queue.reversed() { if case .health(let h) = c.op { return h } }
        return nil
    }

    // MARK: In
    public func receive(_ m: LiveMessage) {
        switch m.body {
        case .snapshot(let s): take(s)
        case .report(let p): take(p)
        case .hello(let on, let ask):
            setPeer(on)
            guard ask else { return }
            send(LiveMessage(body: .hello(here: here, ask: false)), .ifReachable)
            for r in records where r.doc != nil && (!r.closed || r.peerRev < r.rev || !r.queue.isEmpty) { post(r.id, .ifReachable) }
        case .gone(let id): takeOver(id)
        case .heart(let id, let bpm): if id == model.active?.id { onHeart(id, bpm) }
        }
    }
    private func take(_ s: LiveSnapshot) {
        guard s.owner != me, s.doc.session.startedAt > ignoreBefore else { return }
        if index(s.id) == nil { records.append(LiveRecord(id: s.id, owner: s.owner, doc: nil, health: s.health, touched: nowMs())) }
        guard let i = index(s.id), records[i].owner == s.owner else { return }
        setPeer(s.here)
        // Without a doc and with a number, it is over and settled. A restored backup can offer it again under a newer number:
        // count the number, or the two would answer each other forever.
        let settled = records[i].doc == nil && records[i].rev > 0
        if settled && s.rev > records[i].rev { records[i].rev = s.rev }
        if s.rev > records[i].rev && !settled {
            let moved = records[i].health != s.health
            records[i].rev = s.rev; records[i].health = s.health; records[i].touched = nowMs()
            records[i].queue.removeAll { $0.seq <= s.ack }
            records[i].nextSeq = max(records[i].nextSeq, s.ack + 1)
            var d = s.doc
            LiveMerge.apply(records[i].queue.map(\.op), to: &d)
            show(i, d, s.exercises)
            if moved { onHealth() }
        }
        let r = records[i]
        post(s.id, r.queue.isEmpty && !r.closed ? .ifReachable : .sure)
        settle()
        adoptWaiting()
    }
    private func take(_ p: LiveReport) {
        guard let i = index(p.id) else {
            if !p.commands.isEmpty { send(LiveMessage(body: .gone(p.id)), .sure) }
            return
        }
        guard records[i].owner == me else { return }
        setPeer(p.here)
        if p.here { records[i].joined = true }
        // The follower is ahead: this record was lost and made again.
        if p.rev > records[i].rev { records[i].rev = p.rev + 1 }
        records[i].peerRev = max(records[i].peerRev, p.rev)
        let new = p.commands.filter { $0.seq > records[i].ack }.sorted { $0.seq < $1.seq }
        if let last = new.last, var d = records[i].doc {
            let open = !d.closed, moved = records[i].health
            // It may have been edited in the history since, or deleted there.
            if d.session.endedAt != nil { if let now = model.session(p.id) { d.session = now } else { d.discarded = true } }
            for c in new {
                guard case .health(let h) = c.op else { continue }
                if h == .watch { if open && records[i].health == .phone { records[i].health = .watch } } else if records[i].health == .watch { records[i].health = h }
            }
            let ops = new.map(\.op).filter { if case .health = $0 { false } else { true } }
            LiveMerge.apply(ops, to: &d)
            records[i].ack = last.seq; records[i].rev += 1; records[i].touched = nowMs()
            show(i, d, p.exercises)
            if records[i].health != moved { onHealth() }
        }
        if records[i].doc != nil && records[i].rev > p.rev { post(p.id) }
        settle()
        adoptWaiting()
    }
    /// The owner lost its data, so this device takes the workout over.
    private func takeOver(_ id: String) {
        guard let i = index(id), records[i].owner != me, !records[i].queue.isEmpty else { return }
        records[i].queue = []
        if me == .phone && records[i].health == .watch { records[i].health = .phone }
        records[i].owner = me; records[i].rev += 1; records[i].ack = 0; records[i].peerRev = 0
        save(); post(id); onHealth()
    }

    // MARK: Private
    private func index(_ id: String) -> Int? { records.firstIndex { $0.id == id } }
    private func setPeer(_ on: Bool) { if on != peerHere { peerHere = on; onPeer() } }
    private func save() { try? model.storage.save(records, to: file) }

    /// Notes a change to the workout in progress. False when nothing changed.
    private func capture(_ i: Int, _ a: Session, _ now: Millis) -> Bool {
        guard let was = records[i].doc else {
            // An old workout is going again, from a backup.
            records[i].doc = LiveDoc(session: a, rest: model.rest, restAt: now); records[i].owner = me; records[i].health = me == .watch ? .watch : .phone
            records[i].queue = []; records[i].shown = true; records[i].rev += 1; return true
        }
        records[i].shown = true
        let timer = was.rest != model.rest
        guard was.session != a || timer || was.closed else { return false }
        records[i].doc = LiveDoc(session: a, rest: model.rest, restAt: timer ? now : was.restAt); records[i].touched = now
        if records[i].owner == me { records[i].rev += 1 } else {
            for op in LiveMerge.diff(was.session, a) { records[i].add(op) }
            if timer { records[i].add(.rest(model.rest, at: now)) }
        }
        return true
    }
    /// The workout was finished or discarded on this device.
    private func end(_ i: Int, _ now: Millis) {
        records[i].shown = false; records[i].touched = now
        guard var d = records[i].doc else { return }
        let mine = records[i].owner == me
        if let s = model.session(records[i].id) {
            if mine { records[i].rev += 1 } else {
                // Normally nothing: every log was noted when it happened.
                for op in LiveMerge.diff(d.session, s) { switch op { case .log, .edit: records[i].add(op); default: break } }
                records[i].add(.finish(endedAt: s.endedAt ?? now, fatigue: s.fatigue, note: s.note, zones: s.heartZones))
                records[i].zonesSent = s.heartZones
            }
            d.session = s
        } else {
            d.discarded = true
            if mine { records[i].rev += 1 } else { records[i].add(.discard(seen: Array(d.done))) }
        }
        d.rest = nil; records[i].doc = d
    }
    /// Puts a merged state into AppModel. The record is written after AppModel, so a crash in between repeats a change instead of reversing it.
    private func show(_ i: Int, _ new: LiveDoc, _ exercises: [Exercise]) {
        let before = records[i].doc, id = records[i].id
        var d = new, event: LiveEvent?
        applying = true
        if d.discarded {
            records[i].doc = d; records[i].shown = false
            if model.active?.id == id { model.liveDrop(id); event = .dropped(id) }
        } else {
            // It came back, but another workout is in progress here: finish it at its last set.
            if d.session.endedAt == nil, records[i].owner == me, let other = model.active?.id, other != id {
                let last = d.session.exercises.flatMap(\.sets).compactMap(\.completedAt).max() ?? d.session.startedAt
                LiveMerge.apply([.finish(endedAt: last, fatigue: nil, note: nil)], to: &d)
            }
            if d.session.endedAt != nil { addZones(i, &d) }
            records[i].doc = d
            if d.session.endedAt != nil {
                records[i].shown = false
                if let old = before, old.session.endedAt != nil {
                    finishAgain(i, old, d.session, exercises)
                } else if model.session(id) != nil {
                    // A copy arrived before by the older route (AppModel.receive). It stays.
                    finishAgain(i, d, d.session, exercises)
                } else {
                    let live = model.active?.id == id
                    model.liveFinish(d.session, exercises: exercises)
                    if let s = model.session(id) { records[i].doc?.session = s; if live { event = .finished(s) } }
                }
            } else if model.profile != nil, model.active == nil || model.active?.id == id {
                let isNew = model.active == nil
                if model.active != d.session || model.rest != d.rest { model.liveShow(d.session, rest: d.rest, exercises: exercises) }
                records[i].shown = true; event = .shown(id, new: isNew)
            } else { records[i].shown = false }
        }
        applying = false
        save()
        if let event { onRemote(event) }
    }
    /// Rule 11. Runs before the answer goes out, so the other side cannot settle without it.
    private func addZones(_ i: Int, _ d: inout LiveDoc) {
        guard me == .watch, let z = model.heartZones?(d.session), z != d.session.heartZones else { return }
        d.session.heartZones = z
        if records[i].owner != me, records[i].zonesSent != z, let end = d.session.endedAt {
            records[i].add(.finish(endedAt: end, fatigue: nil, note: nil, zones: z)); records[i].zonesSent = z
        }
    }
    /// Already finished here. If it was edited or deleted in the history since, only sets that were never seen here are added.
    private func finishAgain(_ i: Int, _ old: LiveDoc, _ s: Session, _ exercises: [Exercise]) {
        func plain(_ s: Session) -> Session { var s = s; s.review = nil; s.heartZones = nil; return s }
        // On their own, so that neither an edit in the history nor an older app on the other side loses them.
        if let z = s.heartZones { model.liveZones(s.id, z) }
        var s = s
        if s.heartZones == nil { s.heartZones = model.session(s.id)?.heartZones }
        let mine = model.session(s.id)
        if let mine, plain(mine) == plain(old.session) {
            if plain(mine) != plain(s) { model.liveFinish(s, exercises: exercises) }
            if let now = model.session(s.id) { records[i].doc?.session = now }
            return
        }
        let fresh = LiveMerge.done(s).subtracting(old.done)
        guard !fresh.isEmpty else { return }
        guard let mine else { model.liveFinish(s, exercises: exercises); return }
        var d = LiveDoc(session: mine, restAt: 0)
        var ops: [LiveOp] = []
        for e in s.exercises { for (k, x) in e.sets.enumerated() where fresh.contains(x.id) { ops.append(.log(entry: LiveMerge.bare(e), set: x, index: k)) } }
        LiveMerge.apply(ops, to: &d)
        model.liveFinish(d.session, exercises: exercises)
    }
    /// Shows a workout that is going on elsewhere once nothing is in progress here. Also call after the first settings arrive.
    public func adoptWaiting() {
        guard !applying, model.active == nil, model.profile != nil,
              let i = records.indices.filter({ records[$0].owner != me && !records[$0].closed && !records[$0].shown }).max(by: { (records[$0].doc?.session.startedAt ?? 0) < (records[$1].doc?.session.startedAt ?? 0) }),
              let d = records[i].doc else { return }
        show(i, d, [])
    }
    private func post(_ id: String, _ how: LiveDelivery? = nil) {
        guard let i = index(id) else { return }
        let r = records[i], used = Set(r.doc?.session.exercises.map(\.exerciseId) ?? []), exercises = model.customExercises.filter { used.contains($0.id) }
        if r.owner == me {
            guard let d = r.doc else { return }
            // While nobody follows, only the start and the end are worth queueing.
            let usual: LiveDelivery = r.rev == 1 || r.closed || r.joined ? .sure : .ifReachable
            send(LiveMessage(body: .snapshot(LiveSnapshot(id: id, owner: me, rev: r.rev, ack: r.ack, doc: d, health: r.health, exercises: exercises, here: here))), how ?? usual)
        } else {
            send(LiveMessage(body: .report(LiveReport(id: id, rev: r.rev, commands: r.queue, exercises: exercises, here: here))), how ?? .sure)
        }
    }
    /// Forgets the contents of workouts both sides agree on, and old records.
    private func settle() {
        for i in records.indices where records[i].doc != nil && records[i].closed && (records[i].health != .watch || records[i].doc?.discarded == true) {
            if records[i].owner == me ? records[i].peerRev >= records[i].rev : records[i].queue.isEmpty { records[i].doc = nil }
        }
        let now = nowMs()
        records.removeAll { !$0.shown && now - $0.touched > Self.keep }
        if records.count > 60 { records.removeFirst(records.count - 60) }
        save()
    }
}
