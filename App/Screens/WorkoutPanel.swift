import SwiftUI
import PlatewiseKit

/// Countdown with −15, +15 and Skip, then a clear "Rest over".
struct WorkoutRestRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.plateAccent) private var accent
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let rest = model.rest {
            TimelineView(.periodic(from: Date(), by: 0.5)) { context in
                row(rest, now: context.date.ms)
            }
        }
    }

    private func row(_ rest: RestState, now: Millis) -> some View {
        let over: Bool = rest.isOver(at: now)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                time(rest, now: now)
                Spacer(minLength: 0)
                buttons(over)
            }
            VStack(alignment: .leading, spacing: 8) {
                time(rest, now: now)
                HStack(spacing: 8) { buttons(over) }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(over ? Theme.onAccent(accent) : Color.primary)
        .background(over ? Theme.plate(accent) : Theme.card, in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder private func time(_ rest: RestState, now: Millis) -> some View {
        if rest.isOver(at: now) {
            Label("Rest over", systemImage: "bell.fill").font(.plate(.headline)).fixedSize()
        } else if typeSize.isAccessibilitySize {
            HStack(spacing: 6) {
                Text("Rest")
                countdown(rest, now: now)
            }
            .fixedSize()
            .accessibilityElement(children: .combine)
        } else {
            ring(rest, now: now)
        }
    }

    private func countdown(_ rest: RestState, now: Millis) -> some View {
        Text(clockText(rest.left(at: now).rounded(.up))).font(.plate(.title2)).monospacedDigit()
    }
    /// A ring that empties as the rest runs down.
    private func ring(_ rest: RestState, now: Millis) -> some View {
        let fraction: Double = min(1, max(0, rest.left(at: now) / Double(max(1, rest.total))))
        return ZStack {
            Circle().stroke(Theme.field, lineWidth: 7)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(Theme.ring, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("Rest").font(.caption2).foregroundStyle(.secondary)
                countdown(rest, now: now).minimumScaleFactor(0.5).lineLimit(1)
            }
            .padding(9)
        }
        .frame(width: 76, height: 76)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func buttons(_ over: Bool) -> some View {
        if !over { chip("−15", "15 seconds less rest") { model.addRest(-15) } }
        chip("+15", "15 seconds more rest") { model.addRest(15) }
        chip(over ? "Dismiss" : "Skip", over ? "Dismiss rest timer" : "Skip rest") { model.skipRest() }
    }
    private func chip(_ title: String, _ name: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .fixedSize()
                .padding(.horizontal, 12)
                .frame(minWidth: 48, minHeight: 44)
                // Color.primary, not .primary: the latter would follow the white text of "Rest over".
                .foregroundStyle(Color.primary)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 10))
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .background(Theme.background, in: RoundedRectangle(cornerRadius: 10))
        .accessibilityLabel(name)
    }
}

/// Weight and reps, the hold timer for timed exercises, and reps in reserve.
struct WorkoutInputs: View {
    let current: WorkoutCurrent
    let unit: WeightUnit
    let weight: (Double) -> Void
    let reps: (Int) -> Void
    let rir: (Int?) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    private var weightLabel: String {
        let name: String
        switch current.exercise?.loading {
        case .bodyweight: name = "Added"
        case .perHand: name = "Each hand"
        default: name = "Weight"
        }
        return "\(name) (\(unit.rawValue))"
    }
    private var weightValue: Binding<Double> {
        Binding<Double>(get: { fromKg(current.weightKg, unit) }, set: { weight(toKg($0, unit)) })
    }
    private var repsValue: Binding<Double> {
        Binding<Double>(get: { Double(current.reps) }, set: { reps(Int($0.rounded())) })
    }

    var body: some View {
        VStack(spacing: 10) {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 10) { steppers }
            } else {
                HStack(spacing: 10) { steppers }
            }
            if current.timed, let set = current.set, !set.done {
                WorkoutHoldTimer(target: set.reps, onSeconds: reps)
            }
            if current.set?.type != .warmup {
                WorkoutReserve(value: current.rir, onPick: rir)
            }
        }
    }
    @ViewBuilder private var steppers: some View {
        NumberStepper(label: weightLabel, value: weightValue, step: weightStep(unit, current.exercise))
        NumberStepper(label: current.timed ? "Seconds" : "Reps", value: repsValue, step: current.timed ? 5 : 1, range: 0...999)
    }
}

/// Start and stop a hold; the seconds fill the stepper as it runs.
struct WorkoutHoldTimer: View {
    let target: Int
    let onSeconds: (Int) -> Void
    @State private var from: Date?
    @State private var seconds: Int = 0

    var body: some View {
        Button {
            if from == nil { seconds = 0; from = Date() } else { from = nil }
        } label: {
            Label(from == nil ? "Start hold, target \(target) s" : "Stop at \(seconds) s", systemImage: from == nil ? "play.fill" : "stop.fill")
                .monospacedDigit()
        }
        .buttonStyle(.secondary)
        .task(id: from) { await run() }
    }
    private func run() async {
        guard let from else { return }
        while !Task.isCancelled {
            let now = Int(Date().timeIntervalSince(from))
            if now > 0 && now != seconds { seconds = now; onSeconds(now) }
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
    }
}

/// Optional quick pick: how many more reps you had in you.
struct WorkoutReserve: View {
    let value: Int?
    let onPick: (Int?) -> Void
    @Environment(\.plateAccent) private var accent

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Reps left in the tank (optional)").font(.subheadline).foregroundStyle(.secondary)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { ForEach(0..<5, id: \.self) { choice($0) } }
                VStack(spacing: 6) {
                    HStack(spacing: 6) { ForEach(0..<3, id: \.self) { choice($0) } }
                    HStack(spacing: 6) { ForEach(3..<5, id: \.self) { choice($0) } }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private func choice(_ n: Int) -> some View {
        let on: Bool = value == n
        return Button { onPick(on ? nil : n) } label: {
            Text(n == 4 ? "4+" : "\(n)")
                .font(.headline)
                .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(on ? Theme.onAccent(accent) : Color.primary)
                .background(on ? Theme.plate(accent) : Theme.field, in: RoundedRectangle(cornerRadius: 10))
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(n == 4 ? "4 or more reps left" : "\(n) reps left")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Short undo, gone after a few seconds.
struct WorkoutUndoBar: View {
    let toast: WorkoutToast
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(toast.text).font(.subheadline)
            Spacer(minLength: 0)
            Button("Undo") { toast.undo(); onClose() }
                .font(.headline)
                .frame(minWidth: 60, minHeight: 44)
                .buttonStyle(.borderless)
        }
        .padding(.horizontal, 12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
        .task(id: toast.id) {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            if !Task.isCancelled { onClose() }
        }
    }
}
