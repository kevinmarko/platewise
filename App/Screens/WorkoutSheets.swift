import SwiftUI
import PlatewiseKit

/// What goes on the bar.
struct WorkoutPlatesSheet: View {
    let exercise: Exercise?
    let weightKg: Double
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
            }
            .navigationTitle("Loading")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private var total: some View {
        Text(weightText(weightKg, model.unit)).font(.plate(.largeTitle)).monospacedDigit()
    }
    private var place: String {
        switch exercise?.loading {
        case .perHand: return "in each dumbbell"
        case .bodyweight: return "added to your bodyweight"
        case .stack: return "on the stack"
        default: return ""
        }
    }
    @ViewBuilder private var content: some View {
        total
        if let exercise, let profile = model.profile, Coach.barFor(exercise, profile) > 0 {
            let load = platesPerSide(totalKg: weightKg, barKg: profile.barKg, unit: model.unit, smallestKg: profile.smallestPlateKg, owned: profile.ownedPlates)
            Text("Total, with a \(weightText(profile.barKg, model.unit)) bar")
            BarbellView(weightKg: weightKg, barKg: profile.barKg, unit: model.unit, smallestPlateKg: profile.smallestPlateKg, owned: profile.ownedPlates, height: 130)
            Text(load.plates.isEmpty ? "No plates. Use the empty bar." : "Each side: \(load.plates.map { numText($0) }.joined(separator: ", ")) \(model.unit.rawValue)")
                .font(.headline)
            if load.leftover > 0 {
                Text("\(numText(load.leftover)) \(model.unit.rawValue) can’t be loaded with your plates.")
            }
        } else {
            Text(place)
        }
    }
}

/// Every exercise in the workout: jump, reorder, add, remove.
struct WorkoutExerciseList: View {
    let currentId: String?
    let onSelect: (String) -> Void
    let onAdd: ([Exercise]) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var picking: Bool = false
    @State private var removing: SessionExercise?

    private var entries: [SessionExercise] { model.active?.exercises ?? [] }

    var body: some View {
        NavigationStack {
            List {
                Group {
                    ForEach(entries) { entry in row(entry) }
                        .onMove { from, to in model.moveInWorkout(from: from, to: to) }
                    Button { picking = true } label: { Label("Add Exercise", systemImage: "plus") }
                        .frame(minHeight: 44)
                }
                .listRowBackground(Theme.card)
            }
            .appScreen()
            .listStyle(.plain)
            .navigationTitle("Exercises")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { EditButton() }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .sheet(isPresented: $picking) {
            ExercisePicker(title: "Add Exercises", multi: true) { list in
                picking = false
                onAdd(list)
            }
        }
        .confirmationDialog("Remove exercise?", isPresented: Binding<Bool>(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
            Button("Remove Exercise", role: .destructive) {
                if let removing { model.removeFromWorkout(removing.id) }
                removing = nil
            }
        } message: {
            Text("This also deletes the sets you logged for it.")
        }
    }

    private func state(_ entry: SessionExercise) -> String {
        let done = entry.sets.filter(\.done).count
        var parts: [String] = [done == entry.sets.count && done > 0 ? "All logged" : "\(done) of \(plural(entry.sets.count, "set")) logged"]
        if let group = entry.target?.supersetGroup {
            let partners = entries.filter { $0.id != entry.id && $0.target?.supersetGroup == group }.map { model.name($0.exerciseId) }
            if !partners.isEmpty { parts.append("superset with \(partners.joined(separator: " and "))") }
        }
        if entry.id == currentId { parts.append("showing now") }
        return parts.joined(separator: ", ")
    }

    private func row(_ entry: SessionExercise) -> some View {
        Button { onSelect(entry.id) } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.name(entry.exerciseId)).font(entry.id == currentId ? .headline : .body)
                    Text(state(entry)).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if !entry.sets.isEmpty && entry.sets.allSatisfy(\.done) { Image(systemName: "checkmark").accessibilityHidden(true) }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button {
                if entry.sets.contains(where: \.done) { removing = entry } else { model.removeFromWorkout(entry.id) }
            } label: { Label("Remove", systemImage: "trash") }
            .tint(.red)
        }
    }
}

struct WorkoutSwapSheet: View {
    let entry: SessionExercise
    let onSwap: (Exercise) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var picking: Bool = false

    private var substitutes: [Substitute] {
        guard let ex = model.exercise(entry.exerciseId), let profile = model.profile else { return [] }
        return Coach.substitutes(for: ex, library: model.library, profile: profile)
    }

    var body: some View {
        NavigationStack {
            List {
                Group {
                    if entry.sets.contains(where: \.done) {
                        Text("The sets you logged stay in this workout.").foregroundStyle(.secondary)
                    }
                    ForEach(substitutes, id: \.exercise.id) { item in row(item) }
                    Button { picking = true } label: { Label("Choose from all exercises", systemImage: "magnifyingglass") }
                        .frame(minHeight: 44)
                }
                .listRowBackground(Theme.card)
            }
            .appScreen()
            .listStyle(.plain)
            .navigationTitle("Swap \(model.name(entry.exerciseId))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .sheet(isPresented: $picking) {
            ExercisePicker(title: "Swap Exercise", multi: false) { list in
                picking = false
                if let first = list.first { onSwap(first) }
            }
        }
    }

    private func row(_ item: Substitute) -> some View {
        Button { onSwap(item.exercise) } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.exercise.name)
                Text(item.why).font(.subheadline).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct WorkoutNoteSheet: View {
    let entryId: String
    let name: String
    @State var note: String

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @FocusState private var typing: Bool

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section("Note for \(name)") {
                        TextField("Seat height, grip, how it felt", text: $note, axis: .vertical)
                            .lineLimit(3...8)
                            .focused($typing)
                    }
                }
                .listRowBackground(Theme.card)
            }
            .appScreen()
            .navigationTitle("Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        model.setNote(entryId, note.trimmingCharacters(in: .whitespacesAndNewlines))
                        dismiss()
                    }
                }
            }
            .onAppear { typing = true }
        }
        .presentationDetents([.medium, .large])
    }
}

struct WorkoutCuesSheet: View {
    let exerciseId: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ExerciseDetailView(id: exerciseId)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
