import SwiftUI
import PlatewiseKit

/// A line waiting for the lifter to pick or create its exercise.
private struct PasteTarget: Identifiable {
    let typed: String
    let create: Bool
    var id: String { typed }
}

/// Type or paste a routine, check what was read, then save it.
struct PasteRoutineView: View {
    /// Gets the finished routine. The caller saves it and closes the sheet.
    let onMake: (Routine) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var typed = ParsedRoutine()
    /// A draft from the description replaces the text preview until the text changes.
    @State private var drafted: ParsedRoutine?
    @State private var fixes: [String: RowFix] = [:]
    @State private var target: PasteTarget?

    private var source: ParsedRoutine { drafted ?? typed }

    var body: some View {
        NavigationStack {
            List {
                Group {
                    textSection
                    DescribeRoutineSection { draft in
                        fixes = [:]
                        drafted = draft
                    }
                    preview
                }
                .listRowBackground(Theme.card)
            }
            .appScreen()
            .listStyle(.insetGrouped)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Type or paste")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .safeAreaInset(edge: .bottom) { makeBar }
            .task(id: text) { await read() }
            .sheet(item: $target) { which in sheet(which) }
        }
        .interactiveDismissDisabled(!text.isEmpty)
    }

    private func read() async {
        try? await Task.sleep(for: .milliseconds(350))
        if Task.isCancelled { return }
        typed = RoutineText.parse(text, library: model.library, owned: model.profile?.equipment)
    }

    private var textSection: some View {
        Section {
            TextEditor(text: $text)
                .frame(minHeight: 140)
                .autocorrectionDisabled()
                .accessibilityLabel("Routine text")
                .onChange(of: text) { _, _ in drafted = nil }
            PasteButton(payloadType: String.self) { strings in
                let pasted = strings.joined(separator: "\n")
                Task { @MainActor in text = text.isEmpty ? pasted : text + "\n" + pasted }
            }
        } footer: {
            Text("One exercise per line, for example: Bench press 3x8, rest 2 min. Start a day with a line like Push day.")
        }
    }

    // MARK: Preview

    @ViewBuilder private var preview: some View {
        let parsed = source
        ForEach(Array(parsed.days.enumerated()), id: \.offset) { day in
            Section(day.element.name ?? (parsed.days.count == 1 ? "Exercises" : "Workout \(day.offset + 1)")) {
                ForEach(day.element.exercises) { row in rowView(row) }
            }
        }
        if !parsed.ignored.isEmpty {
            Section("Not read as exercises") {
                ForEach(Array(parsed.ignored.enumerated()), id: \.offset) { item in
                    Text(item.element).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        if parsed.truncated {
            Section { Text("This text is very long, so not all of it was read.") }
        }
    }

    private func rowView(_ row: ParsedExercise) -> some View {
        let shown = RoutineText.applying(fixes, to: row)
        return PasteRow(row: shown ?? row, skipped: shown == nil, exercise: shown?.exerciseId.flatMap { model.exercise($0) },
                        library: model.library, superset: row.superset != nil,
                        fix: { fixes[row.typed] = $0 },
                        choose: { create in target = PasteTarget(typed: row.typed, create: create) })
    }

    // MARK: Saving

    private var result: ParsedRoutine { RoutineText.applying(fixes, to: source) }

    @ViewBuilder private var makeBar: some View {
        let rows = result.exercises
        let ready = rows.filter { $0.exerciseId != nil }.count
        if !source.exercises.isEmpty {
            VStack(spacing: 6) {
                Text(status(rows)).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button("Make this routine") { make() }
                    .buttonStyle(.primary)
                    .disabled(ready == 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Theme.background)
        }
    }

    private func status(_ rows: [ParsedExercise]) -> String {
        let check = rows.filter { $0.confidence == .check }.count
        let missing = rows.filter { $0.exerciseId == nil }.count
        var parts = [plural(rows.count - missing, "exercise")]
        if check > 0 { parts.append("\(check) to check") }
        if missing > 0 { parts.append("\(missing) not matched will be left out") }
        return parts.joined(separator: ", ")
    }

    private func make() {
        // Read again, in case the last keystrokes are newer than the preview.
        let latest = drafted ?? RoutineText.parse(text, library: model.library, owned: model.profile?.equipment)
        let parsed = RoutineText.applying(fixes, to: latest)
        let taken = Set(model.routines.map(\.name))
        guard let routine = RoutineText.makeRoutine(parsed, library: model.library, goal: model.profile?.goal ?? .general, takenNames: taken) else { return }
        onMake(routine)
    }

    // MARK: Sheets

    @ViewBuilder private func sheet(_ which: PasteTarget) -> some View {
        if which.create {
            NavigationStack {
                CustomExerciseForm(initialName: which.typed) { made in
                    fixes[which.typed] = .use(made.id)
                    target = nil
                }
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { target = nil } } }
            }
        } else {
            ExercisePicker(title: "Pick exercise", multi: false) { list in
                if let first = list.first { fixes[which.typed] = .use(first.id) }
            }
        }
    }
}

private struct PasteRow: View {
    let row: ParsedExercise
    let skipped: Bool
    let exercise: Exercise?
    let library: [Exercise]
    let superset: Bool
    let fix: (RowFix?) -> Void
    /// true to create a new exercise, false to pick one.
    let choose: (Bool) -> Void

    var body: some View {
        Menu {
            actions
        } label: {
            HStack(spacing: 12) {
                labels.frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.up.chevron.down").foregroundStyle(.secondary).accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .foregroundStyle(.primary)
        .accessibilityHint("Changes this line")
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: 2) {
            if skipped {
                Text("Skipped").font(.headline).foregroundStyle(.secondary)
            } else {
                Text(exercise?.name ?? "Not matched").font(.headline)
                if !target.isEmpty { Text(target).font(.subheadline) }
                status
            }
            Text(row.line).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
        }
    }

    @ViewBuilder private var status: some View {
        if exercise == nil {
            Label("Pick or create it", systemImage: "questionmark.circle").font(.subheadline.weight(.semibold))
        } else if row.confidence == .check {
            Label("Check this", systemImage: "exclamationmark.triangle").font(.subheadline.weight(.semibold))
        }
    }

    /// The sets and reps as they will be saved.
    private var target: String {
        var byId: [String: Exercise] = [:]
        if let exercise { byId[exercise.id] = exercise }
        guard let entry = RoutineText.entry(row, library: byId) else { return "" }
        let reps = entry.repLo == entry.repHi ? "\(entry.repLo)" : "\(entry.repLo) to \(entry.repHi)"
        let amount = exercise?.isCardio == true ? Cardio.targetText(entry.repLo, entry.repHi) : reps + (exercise?.measure == .seconds ? " seconds" : "")
        var out = "\(plural(entry.sets, "set")) of \(amount), \(entry.restSec) s rest"
        if superset { out += ", superset" }
        if let note = entry.note { out += ". \(note)" }
        return out
    }

    @ViewBuilder private var actions: some View {
        if skipped {
            Button { fix(nil) } label: { Label("Include this line", systemImage: "arrow.uturn.backward") }
        } else {
            if row.confidence == .check, let exercise {
                Button { fix(.use(exercise.id)) } label: { Label("\(exercise.name) is right", systemImage: "checkmark") }
            }
            ForEach(others) { other in
                Button(other.name) { fix(.use(other.id)) }
            }
            Button { choose(false) } label: { Label("Pick another exercise", systemImage: "magnifyingglass") }
            Button { choose(true) } label: { Label("Create \(row.typed)", systemImage: "plus") }
            Button(role: .destructive) { fix(.skip) } label: { Label("Skip this line", systemImage: "trash") }
        }
    }

    private var others: [Exercise] {
        row.alternatives.filter { $0 != exercise?.id }.compactMap { id in library.first { $0.id == id } }
    }
}
