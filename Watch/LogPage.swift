import PlatewiseKit
import SwiftUI

/// The middle page: the set to do now, or the rest.
struct LogPage: View {
    @Environment(AppModel.self) private var model
    @Environment(WatchServices.self) private var services
    @Environment(\.isLuminanceReduced) private var dimmed
    let active: Session
    let visible: Bool
    @State private var adding = false

    var body: some View {
        NavigationStack {
            content
                .padding(.horizontal, 2)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        if services.undoStep != nil && !dimmed {
                            Button { services.undo() } label: { Image(systemName: "arrow.uturn.backward") }.accessibilityLabel("Undo")
                        }
                    }
                }
        }
        .sheet(isPresented: $adding) { ExercisePicker { adding = false } }
    }
    @ViewBuilder private var content: some View {
        if services.resting, let rest = model.rest {
            RestView(rest: rest, active: active)
        } else if let e = services.entry {
            if let set = WorkoutLogic.currentSet(e) {
                if let ex = model.exercise(e.exerciseId), ex.isCardio {
                    CardioEntry(entry: e, set: set, exercise: ex, visible: visible).id(set.id)
                } else {
                    SetEntry(entry: e, set: set, visible: visible).id(set.id)
                }
            } else {
                EntryDone(entry: e, active: active)
            }
        } else {
            VStack(spacing: 10) {
                Text("No exercises yet").font(.headline)
                Button("Add Exercise") { adding = true }.buttonStyle(.primary)
            }
        }
    }
}

/// Exercise name between the arrows to the previous and next one.
struct EntryHeader: View {
    @Environment(AppModel.self) private var model
    @Environment(WatchServices.self) private var services
    let entry: SessionExercise
    @State private var showingHow = false
    var body: some View {
        let list = model.active?.exercises ?? []
        HStack(spacing: 2) {
            arrow("chevron.left", "Previous exercise", -1, list.first?.id != entry.id)
            name
            arrow("chevron.right", "Next exercise", 1, list.last?.id != entry.id)
        }
        .sheet(isPresented: $showingHow) { HowToView(exerciseId: entry.exerciseId) }
    }
    /// The name doubles as the way in to the steps.
    private var name: some View {
        Button { showingHow = true } label: {
            Text(model.name(entry.exerciseId)).font(.headline).lineLimit(2).minimumScaleFactor(0.65).multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows how to do it")
    }
    private func arrow(_ icon: String, _ name: String, _ by: Int, _ on: Bool) -> some View {
        Button { services.move(by) } label: { Image(systemName: icon).frame(width: 28, height: 36).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .opacity(on ? 1 : 0)
            .disabled(!on)
            .accessibilityHidden(!on)
            .accessibilityLabel(name)
    }
}

private struct SetEntry: View {
    enum Field { case weight, reps }
    @Environment(AppModel.self) private var model
    @Environment(WatchServices.self) private var services
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.isLuminanceReduced) private var dimmed
    let entry: SessionExercise
    let set: SetLog
    let visible: Bool
    /// Display units.
    @State private var weight = 0.0
    @State private var reps = 0
    @State private var field = Field.weight
    // The crown turns a plain counter; each notch moves the chosen value one step. Binding the value itself would round it as soon as it gets focus.
    @State private var crown = 0.0
    @State private var notch = 0
    /// The content switches when the wrist drops, which runs onAppear again; dialled-in values must stay.
    @State private var loaded = false
    @FocusState private var crownHere: Bool

    var body: some View {
        // The dimmed look is inside this view, so a weight dialled in before lifting is still there when the wrist comes up.
        Group {
            if dimmed { DimmedSet(entry: entry, set: draft) } else if typeSize.isAccessibilitySize { ScrollView { main } } else { main }
        }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                weight = fromKg(set.weightKg, model.unit)
                reps = set.reps
            }
            // Changed on the iPhone. A number dialled in here stays.
            .onChange(of: set.weightKg) { old, now in if weight == fromKg(old, model.unit) { weight = fromKg(now, model.unit) } }
            .onChange(of: set.reps) { old, now in if reps == old { reps = now } }
            .onChange(of: visible) { _, now in crownHere = now }
            .onChange(of: crown) { _, now in
                let n = Int(now.rounded())
                if n != notch { change(field, by: n - notch); notch = n }
            }
    }
    /// The set with the values now on screen. Untouched weights keep their exact value instead of going through pounds and back.
    private var draft: SetLog {
        var d = set
        if weight != fromKg(set.weightKg, model.unit) { d.weightKg = toKg(weight, model.unit) }
        d.reps = reps
        return d
    }
    private var ex: Exercise? { model.exercise(entry.exerciseId) }
    private var timed: Bool { ex?.measure == .seconds }
    private var main: some View {
        VStack(spacing: 5) {
            EntryHeader(entry: entry)
            Text(caption).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 6) {
                box(.weight, weightLabel, numText(weight))
                box(.reps, timed ? "Seconds" : "Reps", "\(reps)")
            }
            .onAppear { crownHere = visible }
            .focusable()
            .focused($crownHere)
            .digitalCrownRotation($crown, from: -100_000, through: 100_000, by: 1, sensitivity: .medium, isContinuous: false, isHapticFeedbackEnabled: true)
            // As on the iPhone: a set with nothing done is not a set.
            Button("Log") { log() }.buttonStyle(.primary).disabled(reps <= 0)
        }
    }
    private var caption: String {
        let position = WorkoutLogic.position(entry, set)
        guard let last = model.previousSet(entry, set) else { return position }
        return "\(position), last \(setText(last, ex, model.unit))"
    }
    private var weightLabel: String {
        switch ex?.loading {
        case .bodyweight: "Added \(model.unit.rawValue)"
        case .perHand: "\(model.unit.rawValue) each"
        default: model.unit.rawValue
        }
    }
    private func box(_ f: Field, _ label: String, _ value: String) -> some View {
        VStack(spacing: 0) {
            Text(value).font(.plate(.title2)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
            Text(label).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, minHeight: 52)
        .background(WatchTheme.field, in: RoundedRectangle(cornerRadius: 10))
        .overlay { if field == f { RoundedRectangle(cornerRadius: 10).strokeBorder(.tint, lineWidth: 2) } }
        .contentShape(Rectangle())
        .onTapGesture { field = f; crownHere = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(f == .weight ? "Weight" : (timed ? "Seconds" : "Reps"))
        .accessibilityValue(f == .weight ? "\(value) \(label)" : value)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: change(f, by: 1)
            case .decrement: change(f, by: -1)
            @unknown default: break
            }
        }
    }
    private func change(_ f: Field, by n: Int) {
        switch f {
        case .weight: weight = min(9999, max(0, weight + Double(n) * weightStep(model.unit, ex)))
        case .reps: reps = min(9999, max(0, reps + n * (timed ? 5 : 1)))
        }
    }
    private func log() { services.log(entry, set, weightKg: draft.weightKg, reps: reps) }
}

/// Wrist down, not resting.
struct DimmedSet: View {
    @Environment(AppModel.self) private var model
    let entry: SessionExercise
    let set: SetLog
    var body: some View {
        VStack(spacing: 6) {
            Text(model.name(entry.exerciseId)).font(.headline).lineLimit(2)
            Text(setText(set, model.exercise(entry.exerciseId), model.unit)).font(.plate(.title3)).lineLimit(1).minimumScaleFactor(0.6)
            Text(WorkoutLogic.position(entry, set)).font(.footnote)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(.secondary)
    }
}

private struct EntryDone: View {
    @Environment(WatchServices.self) private var services
    let entry: SessionExercise
    let active: Session
    var body: some View {
        let next = WorkoutLogic.nextUp(active)
        VStack(spacing: 8) {
            EntryHeader(entry: entry)
            Text(next == nil ? "Everything is logged" : "All sets logged").font(.footnote).foregroundStyle(.secondary)
            if let next {
                Button("Next exercise") { services.shownEntry = next.id }.buttonStyle(.primary)
            } else {
                Button("Finish") { services.finish() }.buttonStyle(.primary).disabled(active.exercises.allSatisfy { !$0.sets.contains(where: \.done) })
            }
            Button("Add a set") { services.addSet() }.buttonStyle(.secondary)
        }
    }
}

private struct RestView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.isLuminanceReduced) private var dimmed
    let rest: RestState
    let active: Session

    var body: some View {
        let end = rest.endsAt.date
        let start = min(end, (rest.endsAt - Double(rest.total) * 1000).date)
        VStack(spacing: 6) {
            Text(timerInterval: start...end, countsDown: true)
                .font(.plate(.largeTitle))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .multilineTextAlignment(.center)
                .foregroundStyle(dimmed ? .secondary : .primary)
            if !dimmed {
                ProgressView(timerInterval: start...end, countsDown: true, label: { EmptyView() }, currentValueLabel: { EmptyView() })
                    .accessibilityHidden(true)
            }
            next
            if !dimmed {
                HeartRate()
                HStack(spacing: 6) {
                    Button("+15 s") { model.addRest(15) }.accessibilityLabel("Add 15 seconds of rest")
                    Button("Skip") { model.skipRest() }.accessibilityLabel("Skip rest")
                }
                .buttonStyle(.secondary)
            }
        }
    }
    @ViewBuilder private var next: some View {
        if let e = WorkoutLogic.nextUp(active), let set = WorkoutLogic.currentSet(e) {
            VStack(spacing: 0) {
                Text(model.name(e.exerciseId)).lineLimit(1).minimumScaleFactor(0.7)
                Text("\(WorkoutLogic.position(e, set)), \(setText(set, model.exercise(e.exerciseId), model.unit))").foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
            }
            .font(.footnote)
            .accessibilityElement(children: .combine)
        }
    }
}
