import SwiftUI
import PlatewiseKit

/// One finished workout. Push it inside a NavigationStack.
struct SessionDetailView: View {
    let id: String

    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var editing = false
    @State private var changed = false
    @State private var noteDraft = ""
    @State private var removed: HistoryRemovedSet?
    @State private var records: [PersonalRecord] = []
    @State private var confirmingDelete = false
    @State private var sharing = false
    @State private var problem: Problem?
    @FocusState private var noteFocused: Bool

    private enum Problem { case busy, refer, failed }

    var body: some View {
        content
            .onChange(of: model.sessions, initial: true) { _, _ in
                records = HistoryRecords.all(model).filter { $0.sessionId == id }
            }
            .onDisappear { finishEditing() }
            .onChange(of: scenePhase) { _, phase in if phase != .active { saveNote() } }
    }

    @ViewBuilder private var content: some View {
        if let session = model.session(id) {
            list(session)
        } else {
            ContentUnavailableView("Workout not found", systemImage: "calendar", description: Text("It may have been deleted. Your other workouts are in History."))
        }
    }

    private func list(_ session: Session) -> some View {
        List {
            Group {
                header(session)
                if editing {
                    timeSection(session)
                } else {
                    recordSection
                    reviewSection(session)
                    ComparisonSection(session: session)
                    HeartZonesSection(time: session.heartZones)
                }
                ForEach(session.exercises) { entry in exercise(entry) }
                if editing { editNotes(session) } else { readNotes(session) }
                actions(session)
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(session.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if !editing { Button("Share Workout", systemImage: "square.and.arrow.up") { sharing = true } }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(editing ? "Done" : "Edit") { toggleEditing(session) }
            }
        }
        .sheet(isPresented: $sharing) { WorkoutShareSheet(session: session) }
        .alert(problemTitle, isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            if problem == .busy {
                Button("Open Workout") { router.showWorkout = true }
                Button("Cancel", role: .cancel) {}
            } else {
                Button("OK", role: .cancel) {}
            }
        } message: {
            Text(problemMessage)
        }
    }

    // MARK: Sections

    private func header(_ session: Session) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(session.name).font(.plate(.title2))
            Text(session.startedAt.date.formatted(date: .complete, time: .shortened)).foregroundStyle(.secondary)
            Text(summaryLine(session)).foregroundStyle(.secondary)
            if session.source == "watch" {
                Label("Logged on Apple Watch", systemImage: "applewatch").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .listRowSeparator(.hidden)
    }
    private func summaryLine(_ session: Session) -> String {
        let sets = plural(model.totals(session).sets, "set")
        var line = "\(HistoryText.duration(HistoryText.minutes(session))), \(sets)"
        if let cardio = model.cardioTotals(session) { line += ", cardio \(Cardio.totalsText(cardio, model.unit))" }
        return session.isDeload == true ? line + ", deload" : line
    }

    private func title(_ text: String) -> some View {
        Text(text).font(.plate(.headline)).foregroundStyle(.primary)
    }

    @ViewBuilder private var recordSection: some View {
        if !records.isEmpty {
            Section {
                ForEach(records, id: \.self) { record in
                    Label(recordText(record), systemImage: "trophy")
                }
            } header: {
                title("Records Set")
            }
        }
    }
    private func recordText(_ r: PersonalRecord) -> String {
        let ex = model.exercise(r.exerciseId)
        let what: String
        switch r.kind {
        case .e1rm: what = "estimated 1-rep max \(weightText(r.value, model.unit))"
        case .weight: what = "heaviest set, \(HistoryText.set(r.weightKg, r.reps, model.unit, ex))"
        case .reps where ex?.isCardio == true: what = "longest, \(clockText(r.value))"
        case .distance: what = "farthest, \(Cardio.distanceText(r.value, Cardio.distanceUnit(ex, model.unit)))"
        case .reps: what = "\(ex?.measure == .seconds ? "longest set" : "most reps"), \(HistoryText.set(r.weightKg, r.reps, model.unit, ex))"
        }
        return "\(model.name(r.exerciseId)): \(what)"
    }

    @ViewBuilder private func reviewSection(_ session: Session) -> some View {
        let notes = session.review ?? []
        let pain = session.exercises.contains { $0.sets.contains { $0.pain == true } }
        let warn = pain && !notes.contains { $0.kind == .refer }
        if !notes.isEmpty || warn {
            Section {
                ForEach(notes, id: \.self) { note in HistoryReviewRow(note: note, unit: model.unit) }
                if warn {
                    Label("You flagged pain in this workout. If it persists or comes back, see a doctor or physical therapist before loading that movement again.", systemImage: "exclamationmark.triangle")
                }
            } header: {
                title("Notes from this workout")
            }
        }
    }

    private func exercise(_ entry: SessionExercise) -> some View {
        let info = model.exercise(entry.exerciseId)
        return Section {
            if !editing {
                HistoryPlanText(entry: entry, info: info, unit: model.unit)
            }
            ForEach(entry.sets) { set in setRow(entry, set, info) }
            if !editing {
                if entry.sets.isEmpty { Text("No sets recorded.").foregroundStyle(.secondary) }
                if let note = entry.note, !note.isEmpty { Label(note, systemImage: "note.text") }
            } else {
                if let removed, removed.entryId == entry.id {
                    Button("Undo delete set", systemImage: "arrow.uturn.backward") { restore(removed) }
                        .frame(minHeight: 44)
                }
                Button("Add Set", systemImage: "plus") { addSet(entry.id) }
                    .frame(minHeight: 44)
                    .accessibilityLabel("Add set to \(model.name(entry.exerciseId))")
            }
        } header: {
            title(model.name(entry.exerciseId))
        }
    }

    @ViewBuilder private func setRow(_ entry: SessionExercise, _ set: SetLog, _ info: Exercise?) -> some View {
        let warm = set.type == .warmup
        let same = entry.sets.filter { ($0.type == .warmup) == warm }
        let index = same.firstIndex { $0.id == set.id } ?? 0
        let label = "\(warm ? "Warm-up" : "Set") \(index + 1)"
        if editing {
            HistorySetEditor(set: set, label: label, info: info, unit: model.unit) { change in
                edit(entry.id, set.id, change)
            } remove: {
                removeSet(entry.id, set.id)
            }
            .swipeActions {
                Button("Delete", role: .destructive) { removeSet(entry.id, set.id) }
            }
        } else {
            HistorySetRow(set: set, label: label, target: warm ? nil : target(entry, index, info), info: info, unit: model.unit)
        }
    }
    private func target(_ entry: SessionExercise, _ index: Int, _ info: Exercise?) -> String? {
        guard let p = entry.prescription, index < p.reps.count else { return nil }
        if info?.isCardio == true { return Cardio.targetText(p.reps[index], p.reps[index]) }
        guard let kg = p.weightKg else { return HistoryText.reps(p.reps[index], info) }
        return HistoryText.set(kg, p.reps[index], model.unit, info)
    }

    private func timeSection(_ session: Session) -> some View {
        Section {
            DatePicker("Started", selection: startBinding(session), in: ...max(Date(), session.startedAt.date))
            NumberStepper(label: "Duration in minutes", value: durationBinding(session), step: 5, range: 0...1440)
            Text("Changes are saved as you make them.").font(.footnote).foregroundStyle(.secondary)
        } header: {
            title("Date and time")
        }
    }

    private func editNotes(_ session: Session) -> some View {
        Section {
            TextField("Workout note", text: $noteDraft, axis: .vertical)
                .lineLimit(3...8)
                .focused($noteFocused)
                .onChange(of: noteFocused) { _, focused in if !focused { saveNote() } }
            Picker("How worn out you were", selection: fatigueBinding(session)) {
                Text("Not set").tag(0)
                ForEach(1...5, id: \.self) { n in Text("\(n), \(HistoryText.fatigue[n - 1].lowercased())").tag(n) }
            }
        } header: {
            title("Notes")
        }
    }

    @ViewBuilder private func readNotes(_ session: Session) -> some View {
        let fatigue = session.fatigue.flatMap { (1...5).contains($0) ? $0 : nil }
        let note = session.note ?? ""
        if fatigue != nil || !note.isEmpty {
            Section {
                if !note.isEmpty { Text(note) }
                if let fatigue {
                    Text("How worn out you were: \(HistoryText.fatigue[fatigue - 1].lowercased()) (\(fatigue) of 5)")
                        .foregroundStyle(.secondary)
                }
            } header: {
                title("Your notes")
            }
        }
    }

    private func actions(_ session: Session) -> some View {
        VStack(spacing: 12) {
            if editing {
                Button("Done editing") { toggleEditing(session) }.buttonStyle(.primary)
            } else {
                Button("Repeat This Workout") { repeatWorkout() }.buttonStyle(.primary)
            }
            Button("Delete Workout", systemImage: "trash", role: .destructive) { confirmingDelete = true }
                .buttonStyle(.borderless)
                .frame(minHeight: 44)
                .confirmationDialog("Delete this workout?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                    Button("Delete Workout", role: .destructive) { delete() }
                } message: {
                    Text("Its sets and records are removed. You cannot undo this.")
                }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .listRowSeparator(.hidden)
    }

    // MARK: Actions

    private func toggleEditing(_ session: Session) {
        if editing {
            finishEditing()
        } else {
            noteDraft = session.note ?? ""
            editing = true
        }
    }
    /// Saves the note and rebuilds the review after the sets changed.
    private func finishEditing() {
        guard editing else { return }
        saveNote()
        editing = false
        removed = nil
        guard changed, model.session(id) != nil else { return }
        changed = false
        model.updateFinished(id) { s in s.exercises.removeAll { $0.sets.isEmpty } }
        model.refreshReview(id)
    }
    private func saveNote() {
        guard editing, let session = model.session(id) else { return }
        let text = noteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text != (session.note ?? "") else { return }
        model.updateFinished(id) { $0.note = text.isEmpty ? nil : text }
    }
    private func update(_ change: (inout Session) -> Void) {
        changed = true
        model.updateFinished(id, change)
    }
    private func edit(_ entryId: String, _ setId: String, _ change: (inout SetLog) -> Void) {
        update { s in
            guard let e = s.exercises.firstIndex(where: { $0.id == entryId }),
                  let i = s.exercises[e].sets.firstIndex(where: { $0.id == setId }) else { return }
            change(&s.exercises[e].sets[i])
        }
    }
    private func addSet(_ entryId: String) {
        update { s in
            guard let e = s.exercises.firstIndex(where: { $0.id == entryId }) else { return }
            let entry = s.exercises[e]
            let last = entry.sets.last { $0.type != .warmup } ?? entry.sets.last
            let set = SetLog(type: .working, weightKg: last?.weightKg ?? 0, reps: last?.reps ?? entry.target?.repLo ?? 8,
                             rir: last?.rir, done: true, completedAt: last?.completedAt ?? s.endedAt)
            s.exercises[e].sets.append(set)
        }
    }
    private func removeSet(_ entryId: String, _ setId: String) {
        update { s in
            guard let e = s.exercises.firstIndex(where: { $0.id == entryId }),
                  let i = s.exercises[e].sets.firstIndex(where: { $0.id == setId }) else { return }
            removed = HistoryRemovedSet(entryId: entryId, set: s.exercises[e].sets.remove(at: i), index: i)
        }
    }
    private func restore(_ r: HistoryRemovedSet) {
        update { s in
            guard let e = s.exercises.firstIndex(where: { $0.id == r.entryId }),
                  !s.exercises[e].sets.contains(where: { $0.id == r.set.id }) else { return }
            s.exercises[e].sets.insert(r.set, at: min(r.index, s.exercises[e].sets.count))
        }
        removed = nil
    }

    private func startBinding(_ session: Session) -> Binding<Date> {
        Binding(get: { session.startedAt.date }, set: { date in
            update { s in
                let shift = date.ms - s.startedAt
                s.startedAt += shift
                if let end = s.endedAt { s.endedAt = end + shift }
                for e in s.exercises.indices {
                    for i in s.exercises[e].sets.indices {
                        if let at = s.exercises[e].sets[i].completedAt { s.exercises[e].sets[i].completedAt = at + shift }
                    }
                }
            }
        })
    }
    private func durationBinding(_ session: Session) -> Binding<Double> {
        Binding(get: { Double(HistoryText.minutes(session)) }, set: { minutes in
            update { s in s.endedAt = s.startedAt + minutes.rounded() * 60_000 }
        })
    }
    private func fatigueBinding(_ session: Session) -> Binding<Int> {
        Binding(get: { session.fatigue ?? 0 }, set: { n in
            update { s in s.fatigue = n == 0 ? nil : n }
        })
    }

    private func repeatWorkout() {
        if model.active != nil {
            problem = .busy
            return
        }
        do {
            try model.repeatSession(id)
            router.showWorkout = true
        } catch WorkoutError.screeningRefer {
            problem = .refer
        } catch {
            problem = .failed
        }
    }
    private func delete() {
        editing = false
        dismiss()
        model.deleteFinished(id)
    }

    private var problemTitle: String {
        switch problem {
        case .busy: "A workout is in progress"
        case .refer: "Check with a clinician first"
        default: "Could not start the workout"
        }
    }
    private var problemMessage: String {
        switch problem {
        case .busy: "Finish or discard it before starting this one."
        case .refer: "Your health answers say to see a clinician before using suggested weights. Update them in settings once you have."
        default: "Try again."
        }
    }
}
