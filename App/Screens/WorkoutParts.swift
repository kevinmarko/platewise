import SwiftUI
import PlatewiseKit

/// The top card: the movement, which exercise, which set, and what to load.
struct WorkoutBand<Options: View>: View {
    let current: WorkoutCurrent
    let number: Int
    let count: Int
    let onLoad: () -> Void
    let onList: () -> Void
    let onHowTo: () -> Void
    @ViewBuilder var options: Options

    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                if !typeSize.isAccessibilitySize && MovementView.hasDrawing(current.entry.exerciseId) {
                    MovementView(exerciseId: current.entry.exerciseId, height: 80)
                        .frame(width: 88)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.name(current.entry.exerciseId))
                        .font(.plate(.title3))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(position).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                options
            }
            // Cardio has nothing to load; its time is in the panel below.
            if !current.isCardio { load }
            linkRow
        }
        .padding(.vertical, 8)
        // Without this a tap anywhere in the list row would press every button in it.
        .buttonStyle(.borderless)
    }

    /// Stacked outright at the accessibility sizes: ViewThatFits kept these side by side there and broke the words.
    @ViewBuilder private var linkRow: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) { links }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { links }
                VStack(alignment: .leading, spacing: 8) { links }
            }
        }
    }
    @ViewBuilder private var links: some View {
        link("Exercise \(number) of \(count)", "list.bullet", "Shows all exercises", onList)
        if current.exercise != nil {
            link("How To", "play.circle", "Shows how to do this exercise, step by step", onHowTo)
        }
    }
    private func link(_ title: String, _ icon: String, _ hint: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.headline)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(minHeight: 44)
                .foregroundStyle(Color.primary)
                .background(Theme.field, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityHint(hint)
    }

    private var position: String {
        current.set.map { WorkoutLogic.position(current.entry, $0) } ?? "All sets logged"
    }
    private var bar: Double {
        guard let ex = current.exercise, let profile = model.profile else { return 0 }
        return Coach.barFor(ex, profile)
    }
    private var weight: String {
        if current.exercise?.loading == .bodyweight {
            return current.weightKg == 0 ? "Bodyweight" : "+\(weightText(current.weightKg, model.unit))"
        }
        return weightText(current.weightKg, model.unit)
    }

    private var load: some View {
        Button(action: onLoad) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { loadContent }
                VStack(alignment: .leading, spacing: 8) { loadContent }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(weight). Show loading")
    }
    @ViewBuilder private var loadContent: some View {
        Text(weight).font(.plate(.largeTitle)).monospacedDigit().fixedSize()
        if bar > 0, let profile = model.profile {
            BarbellView(weightKg: current.weightKg, barKg: profile.barKg, unit: model.unit, smallestPlateKg: profile.smallestPlateKg, owned: profile.ownedPlates, height: 72)
                .frame(minWidth: 150)
        }
        if current.exercise?.loading == .perHand { Text("in each hand").font(.headline) }
    }
}

struct WorkoutPainNote: View {
    let flagged: Bool
    let before: Bool
    let onSwap: () -> Void

    private var text: String {
        let first = flagged ? "Pain flagged. Stop this exercise if it hurts; don’t train through it. " : "You flagged pain on this exercise before. "
        let second = before ? "Swap to another exercise and see a doctor or physical therapist." : "If it is sharp or keeps coming back, see a doctor or physical therapist."
        return first + second
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label { Text(text) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                .font(.subheadline)
            Button("Swap Exercise", action: onSwap)
                .font(.headline)
                .frame(minHeight: 44)
                .buttonStyle(.borderless)
        }
    }
}

struct WorkoutSetRow: View {
    let entry: SessionExercise
    let set: SetLog
    let exercise: Exercise?
    let unit: WeightUnit
    let kg: Double
    let reps: Int
    var distance: Double?
    let previous: SetLog?
    let selected: Bool
    let onTap: () -> Void

    @Environment(\.plateAccent) private var accent

    /// The working set's number, or W, D, F for the other kinds.
    private var mark: String {
        switch set.type {
        case .warmup: return "W"
        case .drop: return "D"
        case .failure: return "F"
        case .working:
            let same = entry.sets.filter { $0.type != .warmup }
            return "\((same.firstIndex { $0.id == set.id } ?? 0) + 1)"
        }
    }
    private var state: String {
        if set.done { return selected ? "Editing" : "Done" }
        return selected ? "Now" : ""
    }
    private var spoken: String {
        func amount(_ kg: Double, _ reps: Int, _ distance: Double?) -> String {
            if exercise?.isCardio == true { return Cardio.spoken(seconds: reps, meters: distance, exercise, unit) }
            return "\(weightText(kg, unit)) for \(reps) \(exercise?.measure == .seconds ? "seconds" : "reps")"
        }
        var out = "\(WorkoutLogic.position(entry, set)), \(amount(kg, reps, distance)), \(set.done ? "logged" : "not logged")"
        if selected { out += ", selected" }
        if set.pain == true { out += ", pain flagged" }
        if let previous { out += ". Last time \(amount(previous.weightKg, previous.reps, previous.distanceM))" }
        return out
    }

    var body: some View {
        Button(action: onTap) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    badge
                    values
                    Spacer(minLength: 8)
                    status
                }
                VStack(alignment: .leading, spacing: 4) {
                    badge
                    values
                    status
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(spoken)
    }
    private var badge: some View {
        Text(mark)
            .font(.subheadline.weight(.bold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(set.done ? Theme.onAccent(accent) : Color.primary)
            .frame(width: 34, height: 34)
            .background {
                if set.done { Circle().fill(Theme.plate(accent)) }
            }
            .overlay {
                if !set.done { Circle().strokeBorder(selected ? Theme.mark(accent) : Theme.steel, lineWidth: selected ? 3 : 1.5) }
            }
    }
    private var values: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(workoutSetText(kg, reps, exercise, unit, distance: distance)).font(.plate(.headline)).monospacedDigit()
            if let previous {
                Text("Last \(workoutSetText(previous.weightKg, previous.reps, exercise, unit, distance: previous.distanceM))").font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
    private var status: some View {
        HStack(spacing: 4) {
            if set.pain == true { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            if set.done { Image(systemName: "checkmark") }
            Text(state)
        }
        .font(.subheadline.weight(.semibold))
    }
}
