import Foundation
import Observation
import PlatewiseKit

/// Ties the model to Health, the haptics and the iPhone, and holds what the workout screens share.
@MainActor @Observable
final class WatchServices {
    static let shared = WatchServices()
    enum UndoStep {
        case logged(LoggedSet), skipped(entry: String, set: SetLog, index: Int)
        /// Logged on the iPhone.
        case elsewhere(entry: String, set: String)
    }

    @ObservationIgnored let model: AppModel
    private(set) var heartRate: Int?
    private(set) var resting = false
    /// Health is not recording this workout any more.
    private(set) var healthLost = false
    private(set) var undoStep: UndoStep?
    /// The exercise the lifter chose; nil follows the workout's order.
    var shownEntry: String?
    /// The workout just finished.
    var summary: Session?
    var problem: String?
    /// Workouts the iPhone has not confirmed. Includes the one in progress, so a crash right after finishing cannot lose it.
    private(set) var unsent: Set<String>

    @ObservationIgnored private let live = LiveWorkout()
    @ObservationIgnored private let buzzer = RestBuzzer()
    @ObservationIgnored private let link = PhoneLink()
    @ObservationIgnored private let partner: LiveLink
    @ObservationIgnored private let zones: HeartZoneRecorder
    @ObservationIgnored private var heartTimeout: Task<Void, Never>?
    /// The app is on screen, also with the wrist down.
    @ObservationIgnored private var front = false
    /// The iPhone opened this app for a workout that has yet to arrive.
    @ObservationIgnored private var expected: Date?
    /// The workout the lifter has opened here. Only then does the Watch record it and tap the wrist.
    @ObservationIgnored private var joined: String? { didSet { if joined != oldValue { defaults.set(joined, forKey: "joined") } } }
    /// Logged sets of the workout in progress, to notice what the iPhone adds.
    @ObservationIgnored private var logged: Set<String> = []
    @ObservationIgnored private var started = false
    @ObservationIgnored private let defaults = UserDefaults.standard
    /// Data from the iPhone that is not in use yet.
    @ObservationIgnored private let inbox = URL.applicationSupportDirectory.appending(path: "from-iphone.bin")

    /// In Debug builds `-demo` starts with made-up data and `-demo-workout` in the middle of a workout, for pictures.
    private static func makeModel() -> AppModel {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-demo") || arguments.contains("-demo-workout") {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("PlatewiseDemo-" + uid())
            let model = AppModel(storage: Storage(root: root), source: "watch")
            DemoData.seed(model)
            if arguments.contains("-demo-workout"), let routine = model.todayRoutine, let day = routine.days.first { _ = try? model.startWorkout(routineId: routine.id, dayId: day.id) }
            return model
        }
        #endif
        return AppModel(source: "watch")
    }

    private init() {
        let model = Self.makeModel()
        self.model = model
        partner = LiveLink(model: model, me: .watch)
        zones = HeartZoneRecorder(model: model)
        joined = UserDefaults.standard.string(forKey: "joined")
        logged = Self.done(model.active)
        let known = Set(model.sessions.map(\.id) + [model.active?.id].compactMap { $0 })
        unsent = Set(UserDefaults.standard.stringArray(forKey: "unsent") ?? []).intersection(known)
    }

    // MARK: Life cycle
    func start() {
        guard !started else { return }
        started = true
        model.onWorkoutChange = { [weak self] _, _ in self?.changed() }
        live.onHeartRate = { [weak self] bpm, at in self?.heart(bpm, at) }
        live.onPaused = { [weak self] in self?.zones.pause() }
        live.onPulse = { [weak self] in self?.buzzer.check() }
        live.onRunning = { [weak self] on in if on { self?.claim() }; self?.scheduleNote() }
        live.cardio = { [model] in model.active.flatMap { model.mostlyCardio($0, planned: true) } }
        live.maySave = { [weak self] in self?.partner.mayKeepHealth($0) ?? false }
        live.onSaved = { [weak self] id, saved in self?.partner.healthResult(id, saved: saved) }
        live.onRecovered = { [weak self] in self?.settleHealth() }
        live.onLost = { [weak self] in self?.healthLost = true; self?.heartRate = nil; self?.zones.pause(); self?.scheduleNote() }
        buzzer.onChange = { [weak self] in self?.resting = $0 }
        link.onActivated = { [weak self] in self?.connected() }
        link.onPayload = { [weak self] in self?.arrived($0, stored: $1) }
        link.onReceived = { [weak self] in self?.confirmed($0) }
        link.onWipe = { [weak self] in self?.wipe($0) }
        link.onLive = { [weak self] in self?.partner.receive($0) }
        link.onLiveFailed = { [weak self] in self?.partner.resend(.queued) }
        link.onReachable = { [weak self] near in if near { self?.partner.hello() } else { self?.partner.lostPeer(); self?.partner.resend() } }
        partner.send = { [weak self] in self?.link.sendLive($0, $1) }
        partner.onRemote = { [weak self] in self?.remote($0) }
        partner.ignoreBefore = defaults.double(forKey: "wipedAt")
        model.onWipe = { [weak self] in self?.partner.reset() }
        partner.start()
        useInbox()
        link.start()
        changed()
        // It was closed before Health had finished with a workout.
        if model.active == nil && !partner.owedHealth.isEmpty { recover() }
    }
    /// On screen again: catch up on anything missed, and make sure a workout has its Health session.
    func becameActive() {
        let back = !front
        front = true
        buzzer.check()
        if model.active != nil { join(); recover() } else { settleHealth() }
        // Not at every raise of the wrist: this wakes the iPhone app.
        if back { partner.hello() }
        sendUnsent()
    }
    func leftScreen() { front = false }
    /// The iPhone started a workout and the lifter wants it here too.
    func openedByPhone() {
        start()
        expected = Date()
        if model.active != nil { join(); recover() } else { partner.hello() }
    }
    func recover() {
        let id = model.active?.id
        live.recover(activeId: id, from: healthStart, endOf: { [model] in model.session($0)?.endedAt?.date }, stillWanted: { [model] in id != nil && model.active?.id == id })
    }
    /// Gives the system time to hand over what the iPhone sent, then lets the app sleep again.
    func finishDelivery() async {
        start()
        for _ in 0..<40 {
            try? await Task.sleep(for: .milliseconds(250))
            if link.idle || Task.isCancelled { break }
        }
        try? await Task.sleep(for: .milliseconds(250))
    }
    /// A workout from the iPhone may have been going for a while.
    private var healthStart: Date? { model.active.flatMap { $0.source == "watch" ? nil : $0.startedAt.date } }
    private static func done(_ s: Session?) -> Set<String> { Set((s?.exercises ?? []).flatMap(\.sets).filter(\.done).map(\.id)) }
    private func changed() {
        partner.localChange()
        noticeSets()
        if let id = model.active?.id, !unsent.contains(id) { unsent.insert(id); storeUnsent() }
        buzzer.set(model.rest)
        scheduleNote()
        if model.saveError != nil { model.saveError = nil; problem = "That change could not be saved. Your Apple Watch may be out of space." }
    }
    private func scheduleNote() {
        guard let s = model.active, s.id == joined || s.source == "watch", let entry = WorkoutLogic.nextUp(s), let set = WorkoutLogic.currentSet(entry) else { buzzer.scheduleNote(needed: false, body: ""); return }
        buzzer.scheduleNote(needed: !live.running && !live.busy, body: "\(model.name(entry.exerciseId)), \(setText(set, model.exercise(entry.exerciseId), model.unit))")
    }

    private func heart(_ bpm: Int, _ at: Date) {
        zones.add(bpm, at: at)
        partner.sendHeart(bpm)
        heartRate = bpm
        // An old number would pass for a live one.
        heartTimeout?.cancel()
        heartTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(60))
            if !Task.isCancelled { self?.heartRate = nil }
        }
    }

    // MARK: Workout
    func start(routine: String, day: String) {
        do { _ = try model.startWorkout(routineId: routine, dayId: day); began() }
        catch WorkoutError.screeningRefer { problem = "Your health answers say to check with a clinician before using ready-made routines. You can change them in Settings on your iPhone." }
        catch { problem = "This workout is no longer in your routines." }
    }
    func startEmpty() { model.startEmpty(); began() }
    private func began() {
        summary = nil; undoStep = nil; shownEntry = nil; heartRate = nil; healthLost = false
        guard let id = model.active?.id else { return }
        joined = id
        partner.here = true
        live.begin(id, from: healthStart) { [model] in model.active?.id == id }
    }
    private func join() {
        expected = nil
        joined = model.active?.id
        partner.here = joined != nil
        if live.running { claim() }
    }
    /// Asks to be the one that saves this workout to Health. Not when saving was turned off on the iPhone for workouts started there.
    private func claim() {
        guard let s = model.active, live.allowed, s.source == "watch" || model.profile?.saveToHealth != false else { return }
        partner.claimHealth(s.id)
    }
    /// The Health side of a workout that is over.
    private func endHealth(_ s: Session) {
        heartRate = nil
        if partner.mayKeepHealth(s.id) { live.finish(s.id, at: s.endedAt?.date ?? Date()) } else { live.discard(); partner.healthResult(s.id, saved: false) }
    }
    /// Tells the iPhone about finished workouts that will not be saved here any more.
    private func settleHealth() {
        guard live.idle else { return }
        for id in partner.owedHealth { partner.healthResult(id, saved: live.wasSaving(id)) }
    }
    /// The exercise on screen.
    var entry: SessionExercise? {
        guard let s = model.active else { return nil }
        return s.exercises.first { $0.id == shownEntry } ?? WorkoutLogic.nextUp(s) ?? s.exercises.last
    }
    private var lastLog = Date.distantPast
    func log(_ entry: SessionExercise, _ set: SetLog, weightKg: Double, reps: Int, distanceM: Double? = nil) {
        // A double tap must not log two sets: between superset partners the next button appears in the same place at once.
        guard Date().timeIntervalSince(lastLog) > 0.5,
              let step = model.logSet(entry.id, set.id, weightKg: weightKg, reps: reps, distanceM: distanceM) else { return }
        lastLog = Date()
        undoStep = .logged(step)
        shownEntry = nil
    }
    func undo() {
        switch undoStep {
        case .logged(let step): model.undo(step); shownEntry = step.exerciseEntryId
        case .elsewhere(let entry, let set): model.unlogSet(entry, set); shownEntry = entry
        case .skipped(let entry, let set, let index): model.restoreSet(entry, set, at: index); shownEntry = entry
        case nil: break
        }
        undoStep = nil
    }
    func skipSet() {
        guard let e = entry, let set = WorkoutLogic.currentSet(e), let gone = model.removeSet(e.id, set.id) else { return }
        undoStep = .skipped(entry: e.id, set: gone.set, index: gone.index)
    }
    func addSet() { if let e = entry { model.addSet(e.id); shownEntry = e.id } }
    func add(_ ex: Exercise) { shownEntry = model.addToWorkout([ex]).first }
    func move(_ by: Int) {
        guard let list = model.active?.exercises, let i = list.firstIndex(where: { $0.id == entry?.id }), list.indices.contains(i + by) else { return }
        shownEntry = list[i + by].id
    }
    func finish() {
        guard let s = model.finishWorkout() else { return }
        endHealth(s)
        summary = s
        left()
        link.send(s)
        useInbox()
    }
    func discard() {
        let id = model.active?.id
        live.discard()
        model.discardWorkout()
        if let id { unsent.remove(id); storeUnsent() }
        left()
        useInbox()
    }
    private func left() {
        undoStep = nil; shownEntry = nil; joined = nil
        // Another workout may have been waiting on the iPhone.
        if front && model.active != nil { join(); recover() } else { partner.here = false }
    }

    // MARK: Shared workout
    /// The iPhone changed the workout.
    private func remote(_ event: LiveEvent) {
        switch event {
        case .shown(_, let new):
            guard new else { return }
            undoStep = nil; shownEntry = nil; heartRate = nil; healthLost = false
            if front || expected.map({ Date().timeIntervalSince($0) < 60 }) == true { join(); recover() }
        case .finished(let s):
            if joined == s.id { summary = s }
            endHealth(s)
            confirmed(s.id)
            left()
            useInbox()
        case .dropped(let id):
            live.discard()
            confirmed(id)
            left()
            useInbox()
        }
    }
    /// Follows the iPhone to the next set, and offers to undo a set logged there.
    private func noticeSets() {
        let now = Self.done(model.active), new = now.subtracting(logged)
        logged = now
        if partner.applying, new.count == 1, let id = new.first, let e = model.active?.exercises.first(where: { $0.sets.contains { $0.id == id } }) {
            undoStep = .elsewhere(entry: e.id, set: id)
            if shownEntry == e.id { shownEntry = nil }
        }
        switch undoStep {
        case .logged(let step): if !now.contains(step.setId) { undoStep = nil }
        case .elsewhere(_, let set): if !now.contains(set) { undoStep = nil }
        default: break
        }
    }
    /// "Delete Everything" on the iPhone. Workouts started here afterwards stay.
    private func wipe(_ at: Double) {
        guard at > defaults.double(forKey: "wipedAt") else { return }
        defaults.set(at, forKey: "wipedAt")
        partner.ignoreBefore = at
        let before = model.active?.id
        try? FileManager.default.removeItem(at: inbox)
        model.wipe(from: at)
        zones.wipe(from: at)
        if let before, model.active?.id != before { live.discard() }
        if model.active == nil { left() }
        summary = nil
        unsent = unsent.intersection(Set(model.sessions.map(\.id) + [model.active?.id].compactMap { $0 }))
        storeUnsent()
    }

    // MARK: iPhone
    func askForData() { link.askForData() }
    private func connected() {
        if model.profile == nil { link.askForData() }
        sendUnsent()
        partner.hello()
        partner.resend()
    }
    private func sendUnsent() { for s in model.sessions where unsent.contains(s.id) { link.send(s) } }
    private func confirmed(_ id: String) { if unsent.remove(id) != nil { storeUnsent() } }
    private func storeUnsent() { defaults.set(Array(unsent), forKey: "unsent") }
    private func arrived(_ data: Data, stored: Bool) {
        // The copy read back at launch can be weeks old when later data came as a file. It must not replace newer data.
        if stored, model.profile != nil {
            let waiting = (try? Data(contentsOf: inbox)).flatMap { WatchWire.unpack(WatchPayload.self, $0) }
            let have = max(defaults.double(forKey: "appliedAt"), waiting?.sentAt ?? 0)
            guard WatchWire.unpack(WatchPayload.self, data)?.replaces(dataSentAt: have, stored: true) == true else { return useInbox() }
        }
        try? data.write(to: inbox, options: .atomic)
        useInbox()
    }
    /// Takes over the iPhone's data, but never during a workout: weights and units would change under the lifter's hands. It then waits for the end.
    private func useInbox() {
        guard model.active == nil, let data = try? Data(contentsOf: inbox) else { return }
        if let p = WatchWire.unpack(WatchPayload.self, data), p.sentAt > defaults.double(forKey: "wipedAt") {
            // A file can arrive after newer data. A big step back means the iPhone's clock was changed.
            if p.replaces(dataSentAt: defaults.double(forKey: "appliedAt"), stored: false) || model.profile == nil {
                model.apply(p, unsent: unsent)
                defaults.set(p.sentAt, forKey: "appliedAt")
                link.confirm(p.sentAt)
            }
        }
        try? FileManager.default.removeItem(at: inbox)
        partner.adoptWaiting()
    }
}
