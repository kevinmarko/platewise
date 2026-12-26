import SwiftUI
import PlatewiseKit

/// Numbers typed for a set that is not logged yet.
struct WorkoutDraft {
    var weightKg: Double?
    var reps: Int?
    /// nil = untouched, .some(nil) = cleared.
    var rir: Int??
    /// Cardio. nil = untouched, 0 = cleared.
    var distanceM: Double?
}

/// UI state that should outlast minimising the workout. Never saved.
@MainActor @Observable
final class WorkoutMemory {
    static let shared = WorkoutMemory()
    /// Only what the lifter picked by hand. Everything else comes from the data.
    var exerciseId: String?
    var setId: String?
    var drafts: [String: WorkoutDraft] = [:]
    var askedForAlerts: Bool = false
    private var workoutId: String?

    func open(_ id: String) {
        guard workoutId != id else { return }
        workoutId = id; exerciseId = nil; setId = nil; drafts = [:]
    }
    func select(_ exercise: String?, set: String? = nil) { exerciseId = exercise; setId = set }
}

/// What the screen is showing, worked out from the data and the selection.
struct WorkoutCurrent {
    var entry: SessionExercise
    /// nil when every set of this exercise is logged.
    var set: SetLog?
    var exercise: Exercise?
    var weightKg: Double
    var reps: Int
    var rir: Int?
    var distanceM: Double?
    var isCardio: Bool { exercise?.isCardio == true }
    var timed: Bool { exercise?.measure == .seconds }
}

/// "115 lb × 6", "8 reps", "30 s" or "30:00, 3.1 mi".
func workoutSetText(_ kg: Double, _ reps: Int, _ exercise: Exercise?, _ unit: WeightUnit, distance: Double? = nil) -> String {
    if exercise?.isCardio == true { return Cardio.setText(seconds: reps, meters: distance, exercise, unit) }
    let timed = exercise?.measure == .seconds
    let amount = timed ? "\(reps) s" : "\(reps)"
    if exercise?.loading == .bodyweight && kg == 0 { return timed ? amount : "\(amount) reps" }
    return "\(weightText(kg, unit)) × \(amount)"
}

enum WorkoutSheet: Identifiable {
    case list, plates, swap, pickSwap, pickAdd, note, cues
    var id: Self { self }
}

/// The undo offered for a few seconds after a change.
struct WorkoutToast: Identifiable {
    let id = UUID()
    var text: String
    var undo: () -> Void
}

/// Under the clock: heart rate from the Watch, or a watch symbol while there is none.
private struct WorkoutWatchStatus: View {
    @Environment(PhoneServices.self) private var services
    @Environment(AppModel.self) private var model
    var body: some View {
        if services.watchFollowing {
            if let bpm = services.liveHeartRate {
                HStack(spacing: 3) {
                    Image(systemName: "heart.fill").foregroundStyle(.red)
                    Text("\(bpm)").monospacedDigit()
                    HeartZoneNow(bpm: bpm).padding(.leading, 3)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(heartRateSpoken(bpm, max: model.profile?.maxHeartRate))
            } else {
                Image(systemName: "applewatch").accessibilityLabel("Also on your Apple Watch")
            }
        }
    }
}

struct WorkoutLogger: View {
    let session: Session
    let onMinimise: () -> Void
    let onFinish: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(PhoneServices.self) private var services
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var heightClass
    @State private var sheet: WorkoutSheet?
    @State private var toast: WorkoutToast?
    @State private var confirmRemove: Bool = false
    @State private var lastTap: Date = .distantPast
    @State private var logged: Int = 0
    /// Changing this rebuilds the number fields, which closes the keyboard.
    @State private var keyboardRound: Int = 0

    private var memory: WorkoutMemory { WorkoutMemory.shared }
    /// Large text or a short screen: the inputs scroll with the list and only the main button stays pinned.
    private var roomy: Bool { !typeSize.isAccessibilitySize && heightClass != .compact }

    private var current: WorkoutCurrent? {
        let list = session.exercises
        guard let entry = list.first(where: { $0.id == memory.exerciseId }) ?? WorkoutLogic.nextUp(session) ?? list.last else { return nil }
        let set: SetLog? = entry.sets.first { $0.id == memory.setId } ?? WorkoutLogic.currentSet(entry)
        let shown: SetLog? = set ?? entry.sets.last
        let draft: WorkoutDraft = set.flatMap { memory.drafts[$0.id] } ?? WorkoutDraft()
        var rir: Int? = set?.rir
        if let typed = draft.rir { rir = typed }
        return WorkoutCurrent(entry: entry, set: set, exercise: model.exercise(entry.exerciseId),
                              weightKg: draft.weightKg ?? shown?.weightKg ?? 0, reps: set.map { amount($0) } ?? 0, rir: rir,
                              distanceM: draft.distanceM ?? set?.distanceM)
    }
    /// Reps or seconds: typed, from the stopwatch, or as planned.
    private func amount(_ s: SetLog) -> Int {
        memory.drafts[s.id]?.reps ?? (s.done ? nil : model.stopwatch(for: s.id)?.seconds()) ?? s.reps
    }

    var body: some View {
        NavigationStack {
            screen
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { bar }
        }
        .onAppear { memory.open(session.id) }
        .sheet(item: $sheet) { which in sheetView(which) }
        .confirmationDialog("Remove exercise?", isPresented: $confirmRemove, titleVisibility: .visible) {
            Button("Remove Exercise", role: .destructive) { if let c = current { remove(c.entry) } }
        } message: {
            Text("This also deletes the sets you logged for it.")
        }
        .sensoryFeedback(.success, trigger: logged)
        .onChange(of: doneSets) { old, now in follow(now.subtracting(old)) }
    }

    private var doneSets: Set<String> { Set(session.exercises.flatMap(\.sets).filter(\.done).map(\.id)) }
    /// Sets logged on the Watch: drop what was typed for them here and move on, unless another exercise is open.
    private func follow(_ new: Set<String>) {
        guard !new.isEmpty else { return }
        for id in new { memory.drafts[id] = nil }
        let here = session.exercises.first { $0.id == memory.exerciseId }
        // An open sheet or dialog is about this exercise; moving on now would point it at another one.
        if let here, sheet == nil, !confirmRemove, here.sets.contains(where: { new.contains($0.id) }) { memory.select(nil) }
    }

    @ToolbarContentBuilder private var bar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button(action: onMinimise) { Image(systemName: "chevron.down") }
                .accessibilityLabel("Minimise workout")
        }
        ToolbarItem(placement: .principal) { elapsed }
        ToolbarItem(placement: .topBarTrailing) {
            Button("Finish", action: onFinish).fontWeight(.semibold)
        }
        ToolbarItemGroup(placement: .keyboard) {
            Spacer()
            Button("Done") { keyboardRound += 1 }
        }
    }
    private var elapsed: some View {
        VStack(spacing: 0) {
            Text(session.startedAt.date, style: .timer)
                .font(.headline)
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .frame(width: 100)
            HStack(spacing: 6) {
                if session.isDeload == true { Text("Deload") }
                WorkoutWatchStatus()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var screen: some View {
        if let c = current {
            exerciseList(c)
                .safeAreaInset(edge: .bottom, spacing: 0) { panel(c) }
        } else {
            VStack(spacing: 16) {
                Text("No exercises yet").font(.plate(.title2))
                Text("Add your first one to start logging.").foregroundStyle(.secondary)
                Button("Add Exercise") { sheet = .pickAdd }.buttonStyle(.primary)
            }
            .multilineTextAlignment(.center)
            .padding(24)
        }
    }

    private func exerciseList(_ c: WorkoutCurrent) -> some View {
        ScrollViewReader { proxy in
            List {
                Group {
                    WorkoutBand(current: c, number: number(c.entry), count: session.exercises.count,
                                onLoad: { memory.select(c.entry.id, set: memory.setId); sheet = .plates }, onList: { sheet = .list },
                                onHowTo: { memory.select(c.entry.id, set: memory.setId); sheet = .cues }) { menu(c) }
                    if !roomy {
                        WorkoutRestRow().listRowSeparator(.hidden).id(Self.restRow)
                        if c.set != nil { inputs(c).listRowSeparator(.hidden) }
                    }
                    Section("Sets") {
                        ForEach(c.entry.sets) { s in row(c, s) }
                    }
                    notes(c)
                }
                .listRowBackground(Theme.card)
            }
            .appScreen()
            .listStyle(.insetGrouped)
            .scrollDismissesKeyboard(.interactively)
            // Also on arrival, so a workout picked up again shows where it was.
            .onAppear { if roomy, let id = c.set?.id { proxy.scrollTo(id) } }
            .onChange(of: c.set?.id) { _, id in
                guard roomy, let id else { return }
                // The rest timer and Undo appear now and cover the bottom of the list. Scroll once they are in.
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(250))
                    withAnimation { proxy.scrollTo(id, anchor: .center) }
                }
            }
            // Otherwise the timer is a row of the list, often below the fold. Bring it into view as a rest starts.
            .onChange(of: doneSets) { old, now in
                guard !roomy, model.rest != nil, !now.subtracting(old).isEmpty else { return }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(250))
                    withAnimation { proxy.scrollTo(Self.restRow, anchor: .center) }
                }
            }
        }
    }
    private static let restRow = "rest"

    private func number(_ entry: SessionExercise) -> Int { (session.exercises.firstIndex { $0.id == entry.id } ?? 0) + 1 }

    // MARK: Notes above the sets

    @ViewBuilder private func notes(_ c: WorkoutCurrent) -> some View {
        let flagged: Bool = c.entry.sets.contains { $0.pain == true }
        let before: Bool = model.sessions.contains { s in
            s.exercises.contains { e in e.exerciseId == c.entry.exerciseId && e.sets.contains { $0.pain == true } }
        }
        if flagged || before {
            WorkoutPainNote(flagged: flagged, before: before) {
                memory.select(c.entry.id, set: memory.setId); sheet = .swap
            }
        }
        if let reason = c.entry.prescription?.reason, !reason.isEmpty {
            Text("\(Text(c.isCardio ? "Why this time." : "Why this weight.").bold()) \(HistoryText.inUnit(reason, model.unit))").font(.subheadline)
        }
        if let note = c.entry.note, !note.isEmpty {
            Text("\(Text("Note.").bold()) \(note)").font(.subheadline)
        }
    }

    // MARK: Set rows

    private func row(_ c: WorkoutCurrent, _ s: SetLog) -> some View {
        let on: Bool = s.id == c.set?.id
        let draft: WorkoutDraft? = memory.drafts[s.id]
        return WorkoutSetRow(entry: c.entry, set: s, exercise: c.exercise, unit: model.unit,
                             kg: draft?.weightKg ?? s.weightKg, reps: amount(s), distance: draft?.distanceM ?? s.distanceM,
                             previous: model.previousSet(c.entry, s), selected: on) {
            keyboardRound += 1
            memory.select(c.entry.id, set: s.id)
        }
        .id(s.id)
        .listRowBackground(on ? Theme.field : Theme.card)
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) { removeSet(c.entry, s) } label: { Label("Delete", systemImage: "trash") }
        }
        .contextMenu { setMenu(c.entry, s, cardio: c.isCardio) }
    }

    @ViewBuilder private func setMenu(_ entry: SessionExercise, _ s: SetLog, cardio: Bool) -> some View {
        if !cardio {
            Picker("Type of set", selection: Binding<SetType>(get: { s.type }, set: { type in model.updateSet(entry.id, s.id) { $0.type = type } })) {
                Text("Warm-up").tag(SetType.warmup)
                Text("Working").tag(SetType.working)
                Text("Drop").tag(SetType.drop)
                Text("Failure").tag(SetType.failure)
            }
            .pickerStyle(.menu)
        }
        Button {
            model.updateSet(entry.id, s.id) { $0.pain = $0.pain == true ? nil : true }
        } label: {
            Label(s.pain == true ? "Remove pain flag" : "Flag pain", systemImage: "exclamationmark.triangle")
        }
        Button(role: .destructive) { removeSet(entry, s) } label: { Label("Delete Set", systemImage: "trash") }
    }

    private func removeSet(_ entry: SessionExercise, _ s: SetLog) {
        memory.select(entry.id)
        guard let gone = model.removeSet(entry.id, s.id) else { return }
        toast = WorkoutToast(text: "Set removed") { model.restoreSet(entry.id, gone.set, at: gone.index) }
    }

    // MARK: Exercise menu

    private func menu(_ c: WorkoutCurrent) -> some View {
        let id: String = c.entry.id
        let flagged: Bool = c.entry.sets.contains { $0.pain == true }
        return Menu {
            Button { memory.select(id); sheet = .swap } label: { Label("Swap Exercise", systemImage: "arrow.left.arrow.right") }
            Button { model.addSet(id); memory.select(id) } label: { Label("Add Set", systemImage: "plus") }
            if !c.isCardio {
                Button { model.addWarmup(id); memory.select(id) } label: { Label("Add Warm-up Set", systemImage: "plus") }
            }
            Button { memory.select(id); sheet = .note } label: { Label(c.entry.note == nil ? "Add note" : "Edit note", systemImage: "note.text") }
            if c.exercise != nil {
                Button { memory.select(id); sheet = .cues } label: { Label("How to Do It", systemImage: "info.circle") }
            }
            Button { togglePain(c.entry) } label: { Label(flagged ? "Remove pain flag" : "Flag pain", systemImage: "exclamationmark.triangle") }
            Button(role: .destructive) {
                memory.select(id)
                if c.entry.sets.contains(where: \.done) { confirmRemove = true } else { remove(c.entry) }
            } label: { Label("Remove Exercise", systemImage: "trash") }
        } label: {
            Image(systemName: "ellipsis")
                .font(.title2.weight(.bold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Exercise options")
    }

    /// Clears every flag on the exercise, or flags the last logged set.
    private func togglePain(_ entry: SessionExercise) {
        memory.select(entry.id, set: memory.setId)
        let flagged = entry.sets.filter { $0.pain == true }
        if !flagged.isEmpty {
            for s in flagged { model.updateSet(entry.id, s.id) { $0.pain = nil } }
        } else if let target = entry.sets.last(where: \.done) ?? WorkoutLogic.currentSet(entry) {
            model.updateSet(entry.id, target.id) { $0.pain = true }
        }
    }

    private func remove(_ entry: SessionExercise) {
        memory.select(nil)
        toast = nil
        model.removeFromWorkout(entry.id)
    }

    // MARK: Bottom panel

    private func panel(_ c: WorkoutCurrent) -> some View {
        VStack(spacing: 10) {
            if let toast {
                WorkoutUndoBar(toast: toast) { self.toast = nil }
            }
            if roomy {
                WorkoutRestRow()
                if c.set != nil { inputs(c) }
            }
            actions(c)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Theme.background)
        .overlay(alignment: .top) { Divider() }
    }

    @ViewBuilder private func inputs(_ c: WorkoutCurrent) -> some View {
        let setId: String = c.set?.id ?? ""
        Group {
            if let ex = c.exercise, ex.isCardio, let set = c.set {
                CardioInputs(exercise: ex, set: set, seconds: c.reps, meters: c.distanceM, unit: model.unit,
                             onSeconds: { n in edit(setId) { $0.reps = n } },
                             onMeters: { m in edit(setId) { $0.distanceM = m ?? 0 } },
                             onStart: { edit(setId) { $0.reps = nil } })
            } else {
                WorkoutInputs(current: c, unit: model.unit,
                              weight: { kg in edit(setId) { $0.weightKg = kg } },
                              reps: { n in edit(setId) { $0.reps = n } },
                              rir: { v in edit(setId) { $0.rir = .some(v) } })
            }
        }
        .id("\(setId) \(keyboardRound)")
    }

    private func edit(_ setId: String, _ change: (inout WorkoutDraft) -> Void) {
        var draft = memory.drafts[setId] ?? WorkoutDraft()
        change(&draft)
        memory.drafts[setId] = draft
    }

    @ViewBuilder private func actions(_ c: WorkoutCurrent) -> some View {
        if let set = c.set {
            if set.done {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { editButtons(c, set) }
                    VStack(spacing: 10) { editButtons(c, set) }
                }
            } else {
                Button { log(c, set) } label: { Label("Log Set", systemImage: "checkmark") }
                    .buttonStyle(.primary)
                    .disabled(c.reps <= 0 && !(c.isCardio && (c.distanceM ?? 0 > 0 || model.stopwatch(for: set.id)?.isRunning == true)))
            }
        } else {
            if let next = WorkoutLogic.nextUp(session) {
                Button("Next: \(model.name(next.exerciseId))") { memory.select(nil) }.buttonStyle(.primary)
            } else {
                Button("Finish Workout", action: onFinish).buttonStyle(.primary)
            }
            Button("Add Set") { model.addSet(c.entry.id); memory.select(c.entry.id) }.buttonStyle(.secondary)
        }
    }

    @ViewBuilder private func editButtons(_ c: WorkoutCurrent, _ set: SetLog) -> some View {
        Button("Mark Not Done") {
            model.unlogSet(c.entry.id, set.id)
            memory.select(c.entry.id, set: set.id)
        }
        .buttonStyle(.secondary)
        Button("Save Changes") { save(c, set) }.buttonStyle(.primary)
    }

    private func save(_ c: WorkoutCurrent, _ set: SetLog) {
        let kg: Double = c.weightKg, reps: Int = c.reps, rir: Int? = c.rir
        let distance: Double? = c.distanceM.flatMap { $0 > 0 ? $0 : nil }
        model.updateSet(c.entry.id, set.id) { $0.weightKg = kg; $0.reps = reps; $0.rir = rir; $0.distanceM = distance }
        memory.drafts[set.id] = nil
        memory.select(c.entry.id)
        keyboardRound += 1
        logged += 1
    }

    private func log(_ c: WorkoutCurrent, _ set: SetLog) {
        // A double tap must not log two sets.
        guard Date().timeIntervalSince(lastTap) > 0.5 else { return }
        lastTap = Date()
        let entryId: String = c.entry.id
        // A running stopwatch stops here. The screen has not counted along, so read it now.
        let timer: CardioStopwatch? = c.isCardio ? model.stopwatch(for: set.id) : nil
        let reps: Int = timer?.isRunning == true ? max(1, timer?.seconds() ?? 1) : c.reps
        let typed = WorkoutDraft(weightKg: c.weightKg, reps: reps, rir: .some(c.rir), distanceM: c.distanceM)
        guard let done = model.logSet(entryId, set.id, weightKg: c.isCardio ? 0 : c.weightKg, reps: reps,
                                      rir: set.type == .warmup || c.isCardio ? nil : c.rir, distanceM: c.distanceM) else { return }
        memory.drafts[set.id] = nil
        memory.select(nil)
        keyboardRound += 1
        logged += 1
        toast = WorkoutToast(text: "Logged \(workoutSetText(c.weightKg, reps, c.exercise, model.unit, distance: c.distanceM))") {
            guard model.undo(done) else { return } // already undone on the Watch
            memory.select(done.exerciseEntryId, set: done.setId)
            // What was typed stays on screen, so logging again carries the weight forward again.
            memory.drafts[done.setId] = typed
        }
        if done.rest > 0 && !memory.askedForAlerts {
            memory.askedForAlerts = true
            Task { await services.askForAlerts() }
        }
    }

    // MARK: Sheets

    @ViewBuilder private func sheetView(_ which: WorkoutSheet) -> some View {
        if which == .list {
            WorkoutExerciseList(currentId: current?.entry.id,
                                onSelect: { id in memory.select(id); sheet = nil },
                                onAdd: add)
        } else if which == .pickAdd {
            ExercisePicker(title: "Add Exercises", multi: true) { list in add(list) }
        } else if let c = current {
            if which == .plates {
                WorkoutPlatesSheet(exercise: c.exercise, weightKg: c.weightKg)
            } else if which == .swap {
                WorkoutSwapSheet(entry: c.entry, onSwap: { ex in swap(c.entry.id, ex) })
            } else if which == .note {
                WorkoutNoteSheet(entryId: c.entry.id, name: model.name(c.entry.exerciseId), note: c.entry.note ?? "")
            } else if which == .cues {
                WorkoutCuesSheet(exerciseId: c.entry.exerciseId)
            }
        }
    }

    private func add(_ list: [Exercise]) {
        let ids = model.addToWorkout(list)
        if let first = ids.first { memory.select(first) }
        sheet = nil
    }
    private func swap(_ entryId: String, _ ex: Exercise) {
        toast = nil
        memory.select(model.swapExercise(entryId, for: ex))
        sheet = nil
    }
}
