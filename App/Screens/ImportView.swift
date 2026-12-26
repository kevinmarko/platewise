import SwiftUI
import PlatewiseKit

/// The file that was picked, kept so it can be read again with another unit or date order.
struct ImportSource: Identifiable {
    let id = UUID()
    var data: Data
    var options: WorkoutImport.Options
    var parsed: WorkoutImport.ParsedFile
}

/// Reads off the main thread: years of history must not freeze the screen.
func readImport(_ data: Data, _ options: WorkoutImport.Options) async throws -> WorkoutImport.ParsedFile {
    try await Task.detached(priority: .userInitiated) { try WorkoutImport.parse(data, options: options) }.value
}

/// Shows what a Strong or Hevy file holds, lets matches be corrected, then imports with undo.
struct ImportView: View {
    let source: ImportSource
    /// Called with what was added, and with nil when that is undone.
    let onImported: (WorkoutImport.Receipt?) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var plan: WorkoutImport.Plan?
    @State private var choices: [String: WorkoutImport.Choice] = [:]
    @State private var unit: WeightUnit = .lb
    @State private var dayFirst: Bool = false
    @State private var searching: WorkoutImport.NameMatch?
    @State private var receipt: WorkoutImport.Receipt?
    @State private var problem: String?
    @State private var rereading = false

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Import")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(receipt == nil ? "Cancel" : "Close") { dismiss() }
                    }
                }
        }
        .onAppear { start() }
        .onChange(of: unit) { _, _ in reread() }
        .onChange(of: dayFirst) { _, _ in reread() }
        .sheet(item: $searching) { name in
            ExercisePicker(title: "Choose a match", multi: false) { list in
                if let ex = list.first { choices[name.id] = .use(ex.id) }
            }
        }
        .alert("Not imported", isPresented: hasProblem) {
            Button("OK") { problem = nil }
        } message: {
            Text(problem ?? "")
        }
    }

    private var hasProblem: Binding<Bool> {
        Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })
    }

    @ViewBuilder private var content: some View {
        if let receipt {
            done(receipt)
        } else if let plan {
            preview(plan)
        } else {
            ProgressView()
        }
    }

    private func start() {
        guard plan == nil else { return }
        unit = source.options.unit
        dayFirst = source.options.dayFirst
        plan = model.planImport(source.parsed)
    }

    private func reread() {
        var options = source.options
        guard plan != nil else { return }
        options.unit = unit
        options.dayFirst = dayFirst
        let data = source.data
        // The preview is out of date until the file has been read again.
        rereading = true
        Task {
            do {
                let parsed = try await readImport(data, options)
                // A later change wins.
                if options.unit == unit && options.dayFirst == dayFirst { plan = model.planImport(parsed); rereading = false }
            } catch {
                problem = error.localizedDescription
            }
        }
    }

    // MARK: Preview

    private func preview(_ plan: WorkoutImport.Plan) -> some View {
        Form {
            Group {
                summary(plan)
                if plan.unitAssumed { unitSection }
                if plan.dateOrderAssumed { dateSection }
                names("Check these", plan.unsure, footer: "These could be an exercise you know. Tap one to choose, or leave it to create a new exercise.")
                names("New exercises", plan.unknown, footer: "Not in the library. Tap one if it should be an existing exercise.")
                names("Matched", plan.matched, footer: nil)
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .safeAreaInset(edge: .bottom) {
            if !plan.workouts.isEmpty {
                Button("Import \(plural(plan.workouts.count, "workout"))") { save(plan) }
                    .buttonStyle(.primary)
                    .disabled(rereading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Theme.background)
            }
        }
    }

    private func summary(_ plan: WorkoutImport.Plan) -> some View {
        Section("From \(plan.source.rawValue)") {
            if plan.workouts.isEmpty {
                Text("Everything in this file is already here.")
            } else {
                LabeledContent("Workouts", value: "\(plan.workouts.count)")
                LabeledContent("Sets", value: "\(plan.setCount)")
                LabeledContent("Dates", value: range(plan))
            }
            if plan.duplicates > 0 { Text("\(plural(plan.duplicates, "workout")) already here will be left alone.") }
            if plan.skippedRows > 0 { Text("\(plural(plan.skippedRows, "row")) without a lifting set, such as cardio or rest, will be skipped.") }
        }
    }

    private func range(_ plan: WorkoutImport.Plan) -> String {
        guard let first = plan.first, let last = plan.last else { return "" }
        let a = first.date.formatted(date: .abbreviated, time: .omitted)
        let b = last.date.formatted(date: .abbreviated, time: .omitted)
        return a == b ? a : "\(a) to \(b)"
    }

    private var unitSection: some View {
        Section {
            Picker("Weights in this file", selection: $unit) {
                Text("Pounds (lb)").tag(WeightUnit.lb)
                Text("Kilograms (kg)").tag(WeightUnit.kg)
            }
        } footer: {
            Text("The file doesn’t say which unit it uses. Pick the one you used in that app.")
        }
    }

    private var dateSection: some View {
        Section {
            Picker("Dates are written", selection: $dayFirst) {
                Text("Day first").tag(true)
                Text("Month first").tag(false)
            }
        } footer: {
            Text("Check that the dates above look right.")
        }
    }

    @ViewBuilder private func names(_ title: String, _ list: [WorkoutImport.NameMatch], footer: String?) -> some View {
        if !list.isEmpty {
            Section {
                ForEach(list) { name in row(name) }
            } header: {
                Text(title)
            } footer: {
                if let footer { Text(footer) }
            }
        }
    }

    private func row(_ name: WorkoutImport.NameMatch) -> some View {
        Menu {
            ForEach(options(name), id: \.self) { (id: String) in
                Button(model.name(id)) { choices[name.id] = .use(id) }
            }
            Button { searching = name } label: { Label("Search exercises", systemImage: "magnifyingglass") }
            Button { choices[name.id] = .createNew } label: { Label("Create a new exercise", systemImage: "plus") }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(name.name).foregroundStyle(Color.primary)
                Text(target(name)).font(.subheadline).foregroundStyle(Color.secondary)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(name.name), \(target(name)). Change the match")
    }

    private func options(_ name: WorkoutImport.NameMatch) -> [String] {
        var out: [String] = name.suggestions
        if let matched = name.matched, !out.contains(matched) { out.insert(matched, at: 0) }
        return out
    }

    private func target(_ name: WorkoutImport.NameMatch) -> String {
        var id: String? = name.matched
        switch choices[name.id] {
        case .use(let other): id = other
        case .createNew: id = nil
        case nil: break
        }
        let sets = plural(name.setCount, "set")
        if let id { return "Goes to \(model.name(id)), \(sets)" }
        return "Creates a new exercise, \(sets)"
    }

    // MARK: Saving

    private func save(_ plan: WorkoutImport.Plan) {
        do {
            let added = try model.importWorkouts(plan, choices: choices)
            receipt = added
            onImported(added)
        } catch {
            problem = error.localizedDescription
        }
    }

    private func done(_ added: WorkoutImport.Receipt) -> some View {
        VStack(spacing: 16) {
            Text("Added \(plural(added.sessionIds.count, "workout"))").font(.plate(.title2))
            Text("They are in History now.").foregroundStyle(.secondary)
            Button("Done") { dismiss() }.buttonStyle(.primary)
            Button("Undo import") { undo(added) }.buttonStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .padding(24)
    }

    private func undo(_ added: WorkoutImport.Receipt) {
        model.undoImport(added)
        onImported(nil)
        dismiss()
    }
}
