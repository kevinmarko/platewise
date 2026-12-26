import SwiftUI
import PlatewiseKit

/// Sets, reps, weight and rest of one routine exercise, typed or stepped.
struct RoutineAmountFields: View {
    let exercise: Exercise?
    @Binding var entry: RoutineExercise
    /// Which end of the rep range was changed last; that one wins if the two cross.
    @Binding var fewestLast: Bool

    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    private var cardio: Bool { exercise?.isCardio == true }
    private var timed: Bool { exercise?.measure == .seconds }
    private var takesWeight: Bool {
        guard let exercise, !cardio else { return false }
        // A band has no number to load.
        return !(exercise.loading == .bodyweight && exercise.equipment.contains(.band))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            row {
                NumberStepper(label: "Sets", value: whole(\.sets), step: 1, range: 1...20, emptiesOnTyping: true)
                if takesWeight {
                    NumberStepper(label: weightLabel, value: weight, step: weightStep(model.unit, exercise), emptiesOnTyping: true)
                }
            }
            if cardio {
                CardioTimeStepper(seconds: entry.repHi) { time in
                    // One write, so neither end is left behind.
                    var next = entry
                    next.repLo = time
                    next.repHi = time
                    entry = next
                }
            } else {
                row {
                    NumberStepper(label: timed ? "Fewest seconds" : "Fewest reps", value: end(\.repLo, fewest: true), step: timed ? 5 : 1, range: 1...999,
                                  onCommit: order, emptiesOnTyping: true)
                    NumberStepper(label: timed ? "Most seconds" : "Most reps", value: end(\.repHi, fewest: false), step: timed ? 5 : 1, range: 1...999,
                                  onCommit: order, emptiesOnTyping: true)
                }
            }
            NumberStepper(label: "Rest (seconds)", value: whole(\.restSec), step: 15, range: 0...900, emptiesOnTyping: true)
            if takesWeight {
                Text(weightHint).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private func row(@ViewBuilder _ content: () -> some View) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: 10) { content() }
        } else {
            HStack(spacing: 10) { content() }
        }
    }

    private func order() {
        var next = entry
        RoutineLogic.orderReps(&next, keepingFewest: fewestLast)
        if next != entry { entry = next }
    }
    private func whole(_ key: WritableKeyPath<RoutineExercise, Int>) -> Binding<Double> {
        Binding<Double>(get: { Double(entry[keyPath: key]) }, set: { entry[keyPath: key] = Int($0.rounded()) })
    }

    private func end(_ key: WritableKeyPath<RoutineExercise, Int>, fewest: Bool) -> Binding<Double> {
        Binding<Double>(get: { Double(entry[keyPath: key]) }, set: { new in
            fewestLast = fewest
            entry[keyPath: key] = Int(new.rounded())
        })
    }

    /// The empty bar for a barbell lift that has no weight yet, which is what the workout would fill in.
    private var shownKg: Double {
        if let kg = model.routineWeight(entry) { return kg }
        guard let exercise, let profile = model.profile else { return 0 }
        return Coach.barFor(exercise, profile)
    }
    private var weightLabel: String {
        let name: String
        switch exercise?.loading {
        case .bodyweight: name = "Added"
        case .perHand: name = "Each hand"
        default: name = "Weight"
        }
        return "\(name) (\(model.unit.rawValue))"
    }
    private var weight: Binding<Double> {
        Binding<Double>(get: { fromKg(shownKg, model.unit) }, set: { new in
            var next = entry
            // Zero clears a loaded lift back to the suggestion. For bodyweight it means nothing added.
            if new <= 0 && exercise?.loading != .bodyweight {
                next.weightKg = nil
                next.weightSetAt = nil
            } else {
                next.weightKg = toKg(new, model.unit)
                next.weightSetAt = nowMs()
            }
            entry = next
        })
    }
    private var weightHint: String {
        if let typed = Coach.typedWeight(entry, sessions: model.sessions) {
            // A pain flag, a deload week or the plates here can mean something else gets filled in. Say why.
            if let next = model.prescription(entry), abs((next.weightKg ?? 0) - typed) > 0.01 { return next.reason }
            return "Your next workout starts at this weight."
        }
        if (model.routineWeight(entry) ?? 0) > 0 { return "Suggested from your last workout. Type a new number to start there instead." }
        if exercise?.loading == .bodyweight { return "Leave at 0 to use your bodyweight only." }
        if shownKg > 0 { return "That is the empty bar. Change it to start heavier." }
        return "Leave at 0 to choose it in your first workout."
    }
}

/// The page between picking an exercise and having it in the routine: the figure, then what you will do.
struct ExerciseSetupView: View {
    let exercise: Exercise
    /// How many ticked exercises will be added along with this one.
    var others: Int = 0
    let onHowTo: () -> Void
    let onAdd: (RoutineExercise) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var entry: RoutineExercise
    @State private var fewestLast = true

    init(exercise: Exercise, others: Int = 0, onHowTo: @escaping () -> Void, onAdd: @escaping (RoutineExercise) -> Void) {
        self.exercise = exercise
        self.others = others
        self.onHowTo = onHowTo
        self.onAdd = onAdd
        _entry = State(initialValue: RoutineLogic.newExercise(exercise))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // Large text needs the room for the boxes. How to Do It still shows the figure.
                if !typeSize.isAccessibilitySize && MovementView.hasDrawing(exercise.id) {
                    MovementView(exerciseId: exercise.id, height: 180)
                        .frame(maxWidth: .infinity)
                        .card()
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(exercise.name).font(.plate(.title2)).accessibilityAddTraits(.isHeader)
                    Text(exercise.musclesText).font(.subheadline).foregroundStyle(.secondary)
                }
                RoutineAmountFields(exercise: exercise, entry: $entry, fewestLast: $fewestLast).card()
                Button(action: onHowTo) { Label("How to Do It", systemImage: "info.circle") }
                    .buttonStyle(.secondary)
                if others > 0 {
                    Text("Also adds the \(plural(others, "exercise")) you ticked.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(16)
        }
        .appScreen()
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Set Up Exercise")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Button("Add to Routine") {
                // A number still being typed has not been checked against the other end yet.
                var done = entry
                RoutineLogic.orderReps(&done, keepingFewest: fewestLast)
                onAdd(done)
            }
                .buttonStyle(.primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Theme.background)
        }
    }
}

extension Exercise {
    /// "Chest, Triceps, Shoulders": main muscles first, then the helpers.
    var musclesText: String {
        isCardio ? "Cardio" : (primary + secondary).map(\.label).joined(separator: ", ")
    }
}
