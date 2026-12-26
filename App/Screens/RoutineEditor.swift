import SwiftUI
import PlatewiseKit

/// The sheet the editor is showing. `entry` is a RoutineExercise id.
private enum EditorSheet: Identifiable, Hashable {
    case add(day: String)
    case edit(day: String, entry: String)
    case swap(day: String, entry: String)
    case search(day: String, entry: String)
    var id: Self { self }
}

struct RoutineEditor: View {
    let id: String
    /// Opens the exercise picker straight away, for a routine that was just made.
    var startsAdding: Bool

    init(id: String, startsAdding: Bool = false) {
        self.id = id
        self.startsAdding = startsAdding
    }

    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @State private var sheet: EditorSheet?
    @State private var undo: RoutineUndo?
    @State private var problem: StartProblem?
    @State private var showBalance = false
    @State private var openedPicker = false
    @State private var changes = 0

    var body: some View {
        Group {
            if let routine = model.routine(id) {
                list(routine)
                    .safeAreaInset(edge: .bottom) { bottomBar(routine) }
            } else {
                ContentUnavailableView("Routine not found", systemImage: "list.bullet.rectangle")
            }
        }
        .navigationTitle("Edit Routine")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) { shareButton }
            ToolbarItem(placement: .primaryAction) { EditButton() }
        }
        .sheet(item: $sheet) { which in sheetContent(which) }
        .startProblemAlert($problem)
        .sensoryFeedback(.impact, trigger: changes)
        .task { await openPickerIfNew() }
    }

    /// Sends the routine as text that the other person can paste.
    @ViewBuilder private var shareButton: some View {
        if let routine = model.routine(id), routine.days.contains(where: { !$0.exercises.isEmpty }) {
            ShareLink(item: RoutineText.share(routine, library: model.library)) { Image(systemName: "square.and.arrow.up") }
                .accessibilityLabel("Share Routine")
        }
    }

    private func openPickerIfNew() async {
        guard startsAdding, !openedPicker, let day = model.routine(id)?.days.first, day.exercises.isEmpty else { return }
        openedPicker = true
        // Let the push finish before the sheet comes up.
        try? await Task.sleep(for: .milliseconds(450))
        if !Task.isCancelled && sheet == nil { sheet = .add(day: day.id) }
    }

    // MARK: List

    private func list(_ routine: Routine) -> some View {
        List {
            Group {
                Section("Routine Name") {
                    RoutineNameField(label: "Routine Name", value: routine.name) { name in rename(name) }
                        .font(.plate(.title3))
                }
                ForEach(routine.days) { day in
                    workoutSection(routine, day)
                }
                Section {
                    Button {
                        model.addWorkout(routineId: id)
                    } label: {
                        Label("Add Another Workout", systemImage: "plus").frame(minHeight: 44)
                    }
                    .foregroundStyle(.secondary)
                }
                if let reasons = routine.rationale, !reasons.isEmpty {
                    Section("Why This Routine") {
                        ForEach(Array(reasons.enumerated()), id: \.offset) { item in Text(item.element) }
                    }
                }
                Section {
                    DisclosureGroup("Balance", isExpanded: $showBalance) {
                        if showBalance { RoutineBalance(routine: routine) }
                    }
                }
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .listStyle(.insetGrouped)
    }

    private func workoutSection(_ routine: Routine, _ day: RoutineDay) -> some View {
        let single = routine.days.count == 1
        return Section {
            if !single { workoutHeading(routine, day) }
            ForEach(day.exercises) { entry in
                exerciseRow(day, entry)
            }
            .onMove { from, to in move(day.id, from: from, to: to) }
            .onDelete { offsets in
                let ids = offsets.filter { $0 < day.exercises.count }.map { day.exercises[$0].id }
                for entry in ids { remove(day.id, entry) }
            }
            Button {
                sheet = .add(day: day.id)
            } label: {
                Label("Add Exercises", systemImage: "plus")
            }
            .buttonStyle(.primary)
            if !single && !day.exercises.isEmpty {
                Button {
                    start(day.id)
                } label: {
                    Label("Start \(day.name)", systemImage: "play.fill").frame(minHeight: 44)
                }
            }
        } header: {
            if !day.exercises.isEmpty {
                Text("\(plural(day.exercises.count, "exercise")), about \(model.estimateMinutes(day.exercises)) min")
                    .textCase(nil)
            }
        }
    }

    private func workoutHeading(_ routine: Routine, _ day: RoutineDay) -> some View {
        let index = routine.days.firstIndex { $0.id == day.id } ?? 0
        return HStack {
            RoutineNameField(label: "Workout name", value: day.name) { name in
                changeDay(day.id) { $0.name = name }
            }
            .font(.plate(.headline))
            Menu {
                if index > 0 {
                    Button { moveWorkout(day.id, by: -1) } label: { Label("Move Workout Up", systemImage: "arrow.up") }
                }
                if index < routine.days.count - 1 {
                    Button { moveWorkout(day.id, by: 1) } label: { Label("Move Workout Down", systemImage: "arrow.down") }
                }
                Button { duplicateWorkout(day.id) } label: { Label("Duplicate Workout", systemImage: "plus.square.on.square") }
                Button(role: .destructive) { deleteWorkout(day.id) } label: { Label("Delete Workout", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis.circle").frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Options for \(day.name)")
        }
    }

    private func exerciseRow(_ day: RoutineDay, _ entry: RoutineExercise) -> some View {
        let index = day.exercises.firstIndex { $0.id == entry.id } ?? 0
        let linkedNext = RoutineLogic.linkedToNext(day.exercises, index)
        let linkedPrevious = index > 0 && RoutineLogic.linkedToNext(day.exercises, index - 1)
        return Button {
            sheet = .edit(day: day.id, entry: entry.id)
        } label: {
            RoutineExerciseRow(entry: entry, exercise: model.exercise(entry.exerciseId),
                               rx: model.prescription(entry), unit: model.unit,
                               inSuperset: linkedNext || linkedPrevious, startsSuperset: linkedNext && !linkedPrevious)
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) { remove(day.id, entry.id) } label: { Label("Remove", systemImage: "trash") }
            Button { sheet = .swap(day: day.id, entry: entry.id) } label: { Label("Swap", systemImage: "arrow.left.arrow.right") }
                .tint(Theme.steel)
            if index + 1 < day.exercises.count {
                Button { toggleLink(day.id, entry.id) } label: { Label(linkedNext ? "Unlink" : "Superset", systemImage: "link") }
                    .tint(.blue)
            }
        }
        .accessibilityAction(named: "Swap Exercise") { sheet = .swap(day: day.id, entry: entry.id) }
        .accessibilityAction(named: "Remove") { remove(day.id, entry.id) }
        .accessibilityActions {
            if index + 1 < day.exercises.count {
                Button(linkedNext ? "Unlink From Next" : "Superset With Next") { toggleLink(day.id, entry.id) }
            }
        }
    }

    @ViewBuilder private func bottomBar(_ routine: Routine) -> some View {
        VStack(spacing: 0) {
            RoutineUndoBar(undo: $undo)
            if let day = RoutineLogic.nextDay(routine, sessions: model.sessions), !day.exercises.isEmpty {
                Button(routine.days.count == 1 ? "Start" : "Start \(day.name)") { start(day.id) }
                    .buttonStyle(.primary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Theme.background)
            }
        }
    }

    // MARK: Sheets

    @ViewBuilder private func sheetContent(_ which: EditorSheet) -> some View {
        switch which {
        case .add(let day):
            ExercisePicker(onSetUp: { entry in
                model.addEntry(entry, routineId: id, dayId: day)
                changes += 1
            }) { list in
                model.addExercises(list, routineId: id, dayId: day)
                changes += 1
            }
        case .edit(let day, let entry):
            RoutineExerciseSheet(routineId: id, dayId: day, entryId: entry,
                                 onSwap: { sheet = .swap(day: day, entry: entry) },
                                 onRemove: { sheet = nil; remove(day, entry) },
                                 onApplyToAll: { sheet = nil; applyToAll(day, from: entry) })
        case .swap(let day, let entry):
            RoutineSwapSheet(exerciseId: entryValue(day, entry)?.exerciseId ?? "",
                             onPick: { next in swap(day, entry, to: next); sheet = nil },
                             onSearch: { sheet = .search(day: day, entry: entry) })
        case .search(let day, let entry):
            ExercisePicker(title: "Swap Exercise", multi: false) { list in
                if let next = list.first { swap(day, entry, to: next) }
            }
        }
    }

    // MARK: Changes

    private func entryValue(_ dayId: String, _ entryId: String) -> RoutineExercise? {
        model.routine(id)?.days.first { $0.id == dayId }?.exercises.first { $0.id == entryId }
    }
    private func changeDay(_ dayId: String, _ edit: (inout RoutineDay) -> Void) {
        model.updateRoutine(id) { routine in
            if let d = routine.days.firstIndex(where: { $0.id == dayId }) { edit(&routine.days[d]) }
        }
    }
    private func toggleLink(_ dayId: String, _ entryId: String) {
        changeDay(dayId) { day in
            guard let i = day.exercises.firstIndex(where: { $0.id == entryId }) else { return }
            RoutineLogic.setLink(&day.exercises, i, on: !RoutineLogic.linkedToNext(day.exercises, i))
        }
        changes += 1
    }
    private func rename(_ name: String) {
        model.updateRoutine(id) { routine in
            routine.name = name
            if routine.days.count == 1 { routine.days[0].name = name }
        }
    }
    private func start(_ dayId: String) {
        problem = beginWorkout(model, router, routineId: id, dayId: dayId)
    }
    private func move(_ dayId: String, from: IndexSet, to: Int) {
        changeDay(dayId) { day in
            guard to <= day.exercises.count, from.allSatisfy({ $0 < day.exercises.count }) else { return }
            day.exercises.move(fromOffsets: from, toOffset: to)
        }
        changes += 1
    }
    private func remove(_ dayId: String, _ entryId: String) {
        guard let day = model.routine(id)?.days.first(where: { $0.id == dayId }),
              let at = day.exercises.firstIndex(where: { $0.id == entryId }) else { return }
        let gone = day.exercises[at]
        // Remember the whole superset so undo can rebuild it.
        let mates = Set(day.exercises.filter { gone.supersetGroup != nil && $0.supersetGroup == gone.supersetGroup }.map(\.id))
        changeDay(dayId) { $0.exercises.removeAll { $0.id == entryId } }
        changes += 1
        undo = RoutineUndo(message: "\(model.name(gone.exerciseId)) removed") {
            changeDay(dayId) { day in
                guard !day.exercises.contains(where: { $0.id == gone.id }) else { return }
                day.exercises.insert(gone, at: min(at, day.exercises.count))
                for k in day.exercises.indices where mates.contains(day.exercises[k].id) {
                    day.exercises[k].supersetGroup = gone.supersetGroup
                }
            }
        }
    }
    private func swap(_ dayId: String, _ entryId: String, to next: Exercise) {
        let old = entryValue(dayId, entryId).flatMap { model.exercise($0.exerciseId) }
        changeDay(dayId) { day in
            guard let i = day.exercises.firstIndex(where: { $0.id == entryId }) else { return }
            // Reps, seconds and minutes of cardio are not interchangeable, so the range resets when the kind changes.
            let same: Bool = old.map { $0.countsLike(next) } ?? (next.measure == .reps)
            if !same {
                let fresh = RoutineLogic.newExercise(next)
                if old?.isCardio == true || next.isCardio {
                    day.exercises[i].sets = fresh.sets
                    day.exercises[i].rir = fresh.rir
                    day.exercises[i].restSec = fresh.restSec
                }
                day.exercises[i].repLo = fresh.repLo
                day.exercises[i].repHi = fresh.repHi
            }
            // A weight typed for one exercise means nothing for another.
            day.exercises[i].weightKg = nil
            day.exercises[i].weightSetAt = nil
            day.exercises[i].exerciseId = next.id
        }
        changes += 1
    }
    private func applyToAll(_ dayId: String, from entryId: String) {
        guard let source = entryValue(dayId, entryId),
              let before = model.routine(id)?.days.first(where: { $0.id == dayId })?.exercises else { return }
        let measure = model.exercise(source.exerciseId)?.measure ?? .reps
        let cardio = model.exercise(source.exerciseId)?.isCardio == true
        changeDay(dayId) { day in
            for k in day.exercises.indices {
                // Four sets of lifting are not four runs, and the other way round.
                guard (model.exercise(day.exercises[k].exerciseId)?.isCardio == true) == cardio else { continue }
                day.exercises[k].sets = source.sets
                day.exercises[k].rir = source.rir
                day.exercises[k].restSec = source.restSec
                if (model.exercise(day.exercises[k].exerciseId)?.measure ?? .reps) == measure {
                    day.exercises[k].repLo = source.repLo
                    day.exercises[k].repHi = source.repHi
                }
            }
        }
        changes += 1
        undo = RoutineUndo(message: "Settings applied to all") {
            changeDay(dayId) { day in
                for k in day.exercises.indices {
                    guard let old = before.first(where: { $0.id == day.exercises[k].id }) else { continue }
                    day.exercises[k].sets = old.sets
                    day.exercises[k].repLo = old.repLo
                    day.exercises[k].repHi = old.repHi
                    day.exercises[k].rir = old.rir
                    day.exercises[k].restSec = old.restSec
                }
            }
        }
    }
    private func moveWorkout(_ dayId: String, by offset: Int) {
        model.updateRoutine(id) { routine in
            guard let i = routine.days.firstIndex(where: { $0.id == dayId }), routine.days.indices.contains(i + offset) else { return }
            routine.days.swapAt(i, i + offset)
        }
    }
    private func duplicateWorkout(_ dayId: String) {
        model.updateRoutine(id) { routine in
            guard let i = routine.days.firstIndex(where: { $0.id == dayId }) else { return }
            let copy = RoutineLogic.copyDay(routine.days[i], name: "\(routine.days[i].name) copy")
            routine.days.insert(copy, at: i + 1)
        }
    }
    private func deleteWorkout(_ dayId: String) {
        guard let routine = model.routine(id), routine.days.count > 1,
              let at = routine.days.firstIndex(where: { $0.id == dayId }) else { return }
        let gone = routine.days[at]
        // A lone workout takes the routine's name, so undo has to give the old one back.
        let other = routine.days.count == 2 ? routine.days.first { $0.id != dayId } : nil
        model.updateRoutine(id) { r in
            r.days.removeAll { $0.id == dayId }
            if r.days.count == 1 { r.days[0].name = r.name }
        }
        undo = RoutineUndo(message: "\(gone.name) deleted") {
            model.updateRoutine(id) { r in
                guard !r.days.contains(where: { $0.id == gone.id }) else { return }
                if let other, let k = r.days.firstIndex(where: { $0.id == other.id }) { r.days[k].name = other.name }
                r.days.insert(gone, at: min(at, r.days.count))
            }
        }
    }
}

/// Saves as you type, keeps its own draft while focused, and never saves an empty name.
private struct RoutineNameField: View {
    let label: String
    let value: String
    let onSave: (String) -> Void
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField(label, text: $draft)
            .focused($focused)
            .submitLabel(.done)
            .frame(minHeight: 44)
            .onAppear { draft = value }
            .onChange(of: value) { _, new in if !focused { draft = new } }
            .onChange(of: draft) { _, new in
                let name = new.trimmingCharacters(in: .whitespacesAndNewlines)
                if focused && !name.isEmpty && name != value { onSave(name) }
            }
            .onChange(of: focused) { _, now in if !now { draft = value } }
    }
}

private func rangeText(_ entry: RoutineExercise, joiner: String) -> String {
    entry.repLo == entry.repHi ? "\(entry.repLo)" : "\(entry.repLo)\(joiner)\(entry.repHi)"
}

private struct RoutineExerciseRow: View {
    @Environment(\.plateAccent) private var accent
    @Environment(\.dynamicTypeSize) private var typeSize
    let entry: RoutineExercise
    let exercise: Exercise?
    let rx: Prescription?
    let unit: WeightUnit
    let inSuperset: Bool
    let startsSuperset: Bool

    var body: some View {
        HStack(spacing: 10) {
            if inSuperset {
                Capsule().fill(Theme.mark(accent)).frame(width: 4)
            }
            if let exercise, !typeSize.isAccessibilitySize {
                MovementThumbnail(exerciseId: exercise.id)
            }
            VStack(alignment: .leading, spacing: 2) {
                if startsSuperset { Text("Superset").font(.caption.weight(.bold)) }
                Text(exercise?.name ?? "Removed exercise").font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
                if let note = entry.note, !note.isEmpty {
                    Text(note).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityHint("Edits sets, reps and rest")
    }

    private var timed: Bool { exercise?.measure == .seconds }
    /// The routine’s own sets and reps, then the weight the next workout will fill in: "4 sets, 8 reps, 135 lb"
    private var detail: String {
        liftText(entry, exercise, rx.map { Prescription(weightKg: $0.weightKg, reps: [], rir: $0.rir, decision: $0.decision, reason: "") }, unit)
    }
    private var spoken: String {
        let amount = exercise?.isCardio == true ? Cardio.targetText(entry.repLo, entry.repHi) : "\(rangeText(entry, joiner: " to ")) \(timed ? "seconds" : "reps")"
        var out = "\(exercise?.name ?? "Removed exercise"), \(plural(entry.sets, "set")) of \(amount)"
        if exercise?.isCardio != true, let kg = rx?.weightKg, kg > 0 { out += " at \(weightText(kg, unit))" }
        out += ", \(entry.restSec) seconds rest"
        if inSuperset { out += ", in a superset" }
        if let note = entry.note, !note.isEmpty { out += ". \(note)" }
        return out
    }
}

// MARK: Editing one exercise

private struct RoutineExerciseSheet: View {
    let routineId: String
    let dayId: String
    let entryId: String
    let onSwap: () -> Void
    let onRemove: () -> Void
    let onApplyToAll: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var showMore = false
    @State private var fewestLast = true

    private var list: [RoutineExercise] {
        model.routine(routineId)?.days.first { $0.id == dayId }?.exercises ?? []
    }

    var body: some View {
        let list = self.list
        let index = list.firstIndex { $0.id == entryId }
        NavigationStack {
            Form {
                Group {
                    if let index {
                        amounts(list[index])
                        more(list, index)
                        actions(list[index])
                    }
                }
                .listRowBackground(Theme.card)
            }
            .appScreen()
            .navigationTitle(index.map { model.name(list[$0].exerciseId) } ?? "Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.large])
        // Closing the sheet while still typing skips the check between the two rep boxes.
        .onDisappear { change { RoutineLogic.orderReps(&$0, keepingFewest: fewestLast) } }
    }

    private func amounts(_ entry: RoutineExercise) -> some View {
        Section {
            // Read back from the model, so two changes in one go both stick.
            RoutineAmountFields(exercise: model.exercise(entry.exerciseId),
                                entry: Binding<RoutineExercise>(get: { list.first { $0.id == entryId } ?? entry }, set: { next in change { $0 = next } }),
                                fewestLast: $fewestLast)
                .padding(.vertical, 4)
        }
    }

    private func value(_ label: String, _ text: String) -> some View {
        LabeledContent(label) { Text(text).font(.plate(.title3)).monospacedDigit().foregroundStyle(.primary) }
    }

    private func more(_ list: [RoutineExercise], _ index: Int) -> some View {
        let entry = list[index]
        return Section {
            DisclosureGroup("More", isExpanded: $showMore) {
                if model.exercise(entry.exerciseId)?.isCardio != true {
                    Stepper(value: binding(\.rir, entry), in: 0...max(5, entry.rir)) {
                        value("Reps in reserve", "\(entry.rir)")
                    }
                    Text("How many more good reps you could do when you stop a set.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                TextField("Note", text: note(entry), axis: .vertical)
                    .lineLimit(1...4)
                if index + 1 < list.count {
                    Toggle(isOn: superset(list, index)) {
                        VStack(alignment: .leading) {
                            Text("Superset with next")
                            Text("Do this back to back with \(model.name(list[index + 1].exerciseId))")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                if list.count > 1 {
                    Button("Apply these settings to all exercises", action: onApplyToAll)
                }
            }
        }
    }

    private func actions(_ entry: RoutineExercise) -> some View {
        Section {
            Button(action: onSwap) { Label("Swap Exercise", systemImage: "arrow.left.arrow.right") }
            if model.exercise(entry.exerciseId) != nil {
                NavigationLink {
                    ExerciseDetailView(id: entry.exerciseId)
                } label: {
                    Label("Exercise details", systemImage: "info.circle")
                }
            }
            Button(role: .destructive, action: onRemove) { Label("Remove Exercise", systemImage: "trash") }
        }
    }

    private func change(_ edit: (inout RoutineExercise) -> Void) {
        model.updateRoutine(routineId) { routine in
            guard let d = routine.days.firstIndex(where: { $0.id == dayId }),
                  let i = routine.days[d].exercises.firstIndex(where: { $0.id == entryId }) else { return }
            edit(&routine.days[d].exercises[i])
        }
    }
    private func binding(_ key: WritableKeyPath<RoutineExercise, Int>, _ entry: RoutineExercise) -> Binding<Int> {
        Binding<Int>(get: { entry[keyPath: key] }, set: { new in change { $0[keyPath: key] = new } })
    }
    private func note(_ entry: RoutineExercise) -> Binding<String> {
        Binding<String>(get: { entry.note ?? "" }, set: { new in change { $0.note = new.isEmpty ? nil : new } })
    }
    private func superset(_ list: [RoutineExercise], _ index: Int) -> Binding<Bool> {
        Binding<Bool>(get: { RoutineLogic.linkedToNext(list, index) }, set: { on in
            model.updateRoutine(routineId) { routine in
                guard let d = routine.days.firstIndex(where: { $0.id == dayId }),
                      let i = routine.days[d].exercises.firstIndex(where: { $0.id == entryId }) else { return }
                RoutineLogic.setLink(&routine.days[d].exercises, i, on: on)
            }
        })
    }
}

// MARK: Swapping

private struct RoutineSwapSheet: View {
    let exerciseId: String
    let onPick: (Exercise) -> Void
    let onSearch: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private var options: [Substitute] {
        guard let ex = model.exercise(exerciseId), let profile = model.profile else { return [] }
        return Coach.substitutes(for: ex, library: model.library, profile: profile)
    }

    var body: some View {
        let options = self.options
        NavigationStack {
            List {
                Group {
                    Section("Closest Swaps") {
                        if options.isEmpty {
                            Text("No close swap for this one with your equipment.").foregroundStyle(.secondary)
                        }
                        ForEach(options, id: \.exercise.id) { option in
                            Button { onPick(option.exercise) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(option.exercise.name).font(.headline)
                                    Text(option.why).font(.subheadline).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Section {
                        Button(action: onSearch) { Label("Search all exercises", systemImage: "magnifyingglass") }
                    }
                }
                .listRowBackground(Theme.card)
            }
            .appScreen()
            .navigationTitle("Swap Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: Balance

private struct RoutineBalance: View {
    let routine: Routine
    @Environment(AppModel.self) private var model

    private struct Row: Identifiable {
        let muscle: Muscle
        let sets: Double
        let target: [Double]
        var id: Muscle { muscle }
    }

    private var rows: [Row] {
        let planned: [Muscle: Double] = RoutineLogic.plannedSets(routine) { model.exercise($0) }
        var targets: [Muscle: [Double]] = [:]
        if var profile = model.profile {
            profile.goal = routine.goal
            for v in Coach.weeklyVolume(sessions: [], library: model.library, profile: profile, weekStart: weekStart(nowMs())) {
                targets[v.muscle] = v.target
            }
        }
        return planned
            .map { Row(muscle: $0.key, sets: $0.value, target: targets[$0.key] ?? []) }
            .sorted { $0.sets == $1.sets ? $0.muscle.label < $1.muscle.label : $0.sets > $1.sets }
    }

    var body: some View {
        let rows = self.rows
        let scale = max(1, rows.map { max($0.sets, $0.target.last ?? 0) }.max() ?? 1)
        ForEach(Coach.checkRoutine(routine, library: model.library), id: \.self) { hint in
            Label(hint.level == .warn ? "Check this: \(hint.text)" : hint.text,
                  systemImage: hint.level == .warn ? "exclamationmark.triangle" : "info.circle")
                .font(.subheadline)
        }
        if rows.isEmpty {
            Text("Add exercises to see how many sets each muscle gets.").foregroundStyle(.secondary)
        } else {
            Text("Sets from doing each workout once. Main muscles count one set, helpers half a set.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.muscle.label).font(.subheadline.weight(.semibold))
                    ProgressView(value: row.sets, total: scale).accessibilityHidden(true)
                    Text(summary(row)).font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func summary(_ row: Row) -> String {
        let sets = "\(numText(row.sets)) \(row.sets == 1 ? "set" : "sets")"
        guard row.target.count == 2 else { return sets }
        return "\(sets), weekly range \(numText(row.target[0])) to \(numText(row.target[1]))"
    }
}
