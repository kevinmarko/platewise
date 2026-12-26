import SwiftUI
import PlatewiseKit

/// Time and distance of a cardio set, with a stopwatch until it is logged. The pace is worked out from both.
struct CardioInputs: View {
    let exercise: Exercise
    let set: SetLog
    /// What the boxes show: typed numbers, the paused stopwatch or the target.
    let seconds: Int
    let meters: Double?
    let unit: WeightUnit
    let onSeconds: (Int) -> Void
    let onMeters: (Double?) -> Void
    /// The stopwatch starts from here, so a typed time has to go.
    let onStart: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    private var watch: CardioStopwatch? { self.set.done ? nil : model.stopwatch(for: set.id) }
    private var running: Bool { watch?.isRunning == true }

    var body: some View {
        VStack(spacing: 10) {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 10) { boxes }
            } else {
                HStack(spacing: 10) { boxes }
            }
            if Cardio.hasDistance(exercise) { pace }
            if !set.done { stopwatchButton }
        }
    }

    @ViewBuilder private var boxes: some View {
        if let watch, running {
            CardioClock(watch: watch)
        } else {
            CardioTimeStepper(seconds: seconds) { value in
                model.clearStopwatch(set.id)
                onSeconds(value)
            }
        }
        if Cardio.hasDistance(exercise) { CardioDistanceStepper(exercise: exercise, meters: meters, unit: unit, onMeters: onMeters) }
    }

    @ViewBuilder private var pace: some View {
        if !running, let text = Cardio.paceText(seconds: seconds, meters: meters, exercise, unit) {
            paceLine(text)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Cardio.spoken(seconds: seconds, meters: meters, exercise, unit))
        } else if meters ?? 0 <= 0 {
            Text("Distance is optional. Add it to see your pace.")
                .font(.subheadline).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private func paceLine(_ text: String) -> some View {
        HStack(spacing: 6) {
            Text(Cardio.kind(exercise) == .bike ? "Speed" : "Pace").foregroundStyle(.secondary)
            Text(text).font(.plate(.headline)).monospacedDigit()
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var stopwatchButton: some View {
        Button {
            if running { model.pauseStopwatch(set.id) } else { onStart(); model.startStopwatch(set.id) }
        } label: {
            Label(running ? "Pause" : watch == nil ? "Start Stopwatch" : "Resume", systemImage: running ? "pause.fill" : "play.fill")
        }
        .buttonStyle(.secondary)
    }
}

/// The running stopwatch, in the place of the time box.
private struct CardioClock: View {
    let watch: CardioStopwatch

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Time").font(.subheadline).foregroundStyle(.secondary).accessibilityHidden(true)
            TimelineView(.periodic(from: Date(), by: 0.5)) { context in
                let seconds: Int = watch.seconds(at: context.date.ms)
                Text(clockText(Double(seconds)))
                    .font(.plate(.title2))
                    .monospacedDigit()
                    .accessibilityLabel("Stopwatch, \(spokenTime(seconds))")
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
        }
    }
}

/// Minutes and seconds. "25" typed is 25 minutes; "25.30" is 25:30, because the number pad has no colon.
struct CardioTimeStepper: View {
    var label: String = "Time (min:sec)"
    let seconds: Int
    let onSeconds: (Int) -> Void
    @FocusState private var typing: Bool
    @State private var text: String = ""

    private var clock: String { clockText(Double(seconds)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.subheadline).foregroundStyle(.secondary).accessibilityHidden(true)
            HStack(spacing: 0) {
                button("minus", "Less time", -1)
                TextField(clock, text: $text)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.center)
                    .font(.plate(.title2))
                    .monospacedDigit()
                    .focused($typing)
                    .accessibilityLabel("Time in minutes")
                    .accessibilityValue(spokenTime(seconds))
                button("plus", "More time", 1)
            }
            .frame(minHeight: 54)
            .background(Theme.field, in: RoundedRectangle(cornerRadius: 12))
        }
        .onAppear { text = clock }
        .onChange(of: seconds) { _, _ in if !typing { text = clock } }
        .onChange(of: text) { _, new in
            guard typing, let value = Cardio.seconds(typed: new) else { return }
            onSeconds(min(Cardio.maxSeconds, value))
        }
        // Empty while typing, so nobody has to delete "20:00" first. Leaving it empty keeps the old time.
        .onChange(of: typing) { _, now in text = now ? "" : clock }
    }
    private func button(_ icon: String, _ name: String, _ presses: Int) -> some View {
        Button {
            typing = false
            onSeconds(Cardio.nudge(seconds, by: presses))
        } label: { Image(systemName: icon).font(.title3.weight(.semibold)).frame(width: 50, height: 54).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .buttonRepeatBehavior(.enabled)
            .accessibilityLabel(name)
    }
}

/// Miles, kilometers or, on a rower, meters. Zero means none.
struct CardioDistanceStepper: View {
    let exercise: Exercise?
    let meters: Double?
    let unit: WeightUnit
    let onMeters: (Double?) -> Void

    private var shown: DistanceUnit { Cardio.distanceUnit(exercise, unit) }
    private var value: Binding<Double> {
        Binding<Double>(get: { Cardio.fromMeters(meters ?? 0, shown) }, set: { onMeters($0 * shown.meters) })
    }
    var body: some View {
        NumberStepper(label: "Distance (\(shown.rawValue))", value: value, step: shown.step, range: 0...(shown == .m ? 99_999 : 999))
    }
}
