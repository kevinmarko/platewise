import SwiftUI
import PlatewiseKit

/// What one set is logged with.
private enum SetCount: Hashable { case reps, seconds, cardio }

/// Create or edit your own exercise. Put it inside a NavigationStack; the caller closes it in `onSaved`.
struct CustomExerciseForm: View {
    let initialName: String
    let editing: Exercise?
    let onSaved: (Exercise) -> Void

    init(initialName: String = "", editing: Exercise? = nil, onSaved: @escaping (Exercise) -> Void) {
        self.initialName = initialName
        self.editing = editing
        self.onSaved = onSaved
    }

    @Environment(AppModel.self) private var model
    @State private var name = ""
    @State private var pattern: Pattern = .isolation
    @State private var muscle: Muscle?
    @State private var equipment: Set<Equipment> = []
    @State private var loading: Loading = .bodyweight
    @State private var counts: SetCount = .reps
    @State private var cues = ""
    @State private var problem: String?
    @State private var loaded = false

    var body: some View {
        Form {
            Group {
                Section("Name") {
                    TextField("Name", text: $name)
                }
                Section {
                    Picker("Each set counts", selection: $counts) {
                        if !usedOther(.reps) { Text("Reps").tag(SetCount.reps) }
                        if !usedOther(.seconds) { Text("Seconds").tag(SetCount.seconds) }
                        if !usedOther(.cardio) { Text("Time and distance").tag(SetCount.cardio) }
                    }
                } footer: {
                    if counts == .cardio { Text("For cardio such as running or cycling. It does not count toward your muscles\u{2019} weekly sets.") }
                }
                if counts != .cardio {
                    Section {
                        Picker("Movement", selection: $pattern) {
                            ForEach(Pattern.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                        Picker("Main muscle", selection: $muscle) {
                            Text("Choose a Muscle").tag(Muscle?.none)
                            ForEach(Muscle.allCases, id: \.self) { Text($0.label).tag(Muscle?.some($0)) }
                        }
                    }
                }
                Section("Equipment needed") {
                    ForEach(Equipment.allCases, id: \.self) { item in
                        Toggle(item.label, isOn: owns(item))
                    }
                }
                if counts != .cardio {
                    Section {
                        Picker("How you enter weight", selection: $loading) {
                            Text("Barbell with plates").tag(Loading.barbell)
                            Text("Weight in each hand").tag(Loading.perHand)
                            Text("Machine or cable stack").tag(Loading.stack)
                            Text("Bodyweight, plus added weight").tag(Loading.bodyweight)
                            Text("One weight").tag(Loading.single)
                        }
                    }
                }
                Section("Your cues, one per line (optional)") {
                    TextField("Cues", text: $cues, axis: .vertical)
                        .lineLimit(3...8)
                }
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .navigationTitle(editing == nil ? "Create Exercise" : "Edit exercise")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } } }
        .alert("Not yet", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
        .onAppear { load() }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let ex = editing else {
            name = initialName
            return
        }
        name = ex.name
        pattern = ex.pattern
        muscle = ex.primary.first
        equipment = Set(ex.equipment)
        loading = ex.loading
        counts = Self.count(of: ex)
        cues = ex.cues.joined(separator: "\n")
    }

    private static func count(of ex: Exercise) -> SetCount { ex.isCardio ? .cardio : ex.measure == .seconds ? .seconds : .reps }
    /// Once logged, reps cannot become seconds. Seconds and cardio are both times, so those two can still be corrected.
    private func usedOther(_ choice: SetCount) -> Bool {
        guard let editing, model.isUsed(editing.id) else { return false }
        return (Self.count(of: editing) == .reps) != (choice == .reps)
    }

    private func owns(_ item: Equipment) -> Binding<Bool> {
        Binding<Bool>(get: { equipment.contains(item) }, set: { on in
            if on { equipment.insert(item) } else { equipment.remove(item) }
            loading = usualLoading()
        })
    }
    private func usualLoading() -> Loading {
        if equipment.contains(.barbell) { return .barbell }
        if equipment.contains(.dumbbell) { return .perHand }
        if equipment.contains(.machine) || equipment.contains(.cable) { return .stack }
        if equipment.contains(.kettlebell) { return .single }
        return .bodyweight
    }

    private func save() {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty {
            problem = "Give the exercise a name."
            return
        }
        if model.library.contains(where: { $0.id != editing?.id && $0.name.lowercased() == clean.lowercased() }) {
            problem = "You already have an exercise with that name."
            return
        }
        guard muscle != nil || counts == .cardio else {
            problem = "Choose the main muscle it works."
            return
        }
        let needed: [Equipment] = equipment.isEmpty ? [.bodyweight] : Equipment.allCases.filter { equipment.contains($0) }
        let lines = cues.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var out = editing ?? Exercise(id: "custom-\(uid())", name: clean, pattern: pattern, primary: muscle.map { [$0] } ?? [], equipment: needed,
                                      loading: loading, compound: false)
        out.name = clean
        out.equipment = needed
        if counts == .cardio {
            // No muscles, so an older version of the app does not count it as sets for them either.
            out.pattern = .carry
            out.primary = []
            out.secondary = []
            out.loading = .bodyweight
            out.measure = .seconds
            out.compound = false
            out.cardio = true
        } else {
            out.pattern = pattern
            // Keeps any other main muscles from an imported exercise.
            if let muscle, !out.primary.contains(muscle) { out.primary = [muscle] }
            out.secondary.removeAll { out.primary.contains($0) }
            out.loading = loading
            out.measure = counts == .seconds ? .seconds : .reps
            out.compound = pattern != .isolation && pattern != .core
            out.cardio = nil
        }
        out.cues = lines
        out.custom = true
        model.saveCustomExercise(out)
        onSaved(out)
    }
}
