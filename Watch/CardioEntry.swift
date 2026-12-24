import PlatewiseKit
import SwiftUI

/// Time and distance of the cardio set to do now. The crown turns the chosen box; the stopwatch can fill in the time.
struct CardioEntry: View {
    enum Field { case time, distance }
    @Environment(AppModel.self) private var model
    @Environment(WatchServices.self) private var services
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.isLuminanceReduced) private var dimmed
    let entry: SessionExercise
    let set: SetLog
    let exercise: Exercise
    let visible: Bool
    /// nil until dialled in here.
    @State private var typedSeconds: Int?
    /// Metres. 0 means none.
    @State private var typedMeters: Double?
    @State private var field = Field.time
    // A plain counter, as in SetEntry.
    @State private var crown = 0.0
    @State private var notch = 0
    @FocusState private var crownHere: Bool

    private var watch: CardioStopwatch? { model.stopwatch(for: set.id) }
    private var running: Bool { watch?.isRunning == true }
    private var seconds: Int { typedSeconds ?? watch?.seconds() ?? set.reps }
    private var meters: Double { typedMeters ?? set.distanceM ?? 0 }
    private var unit: DistanceUnit { Cardio.distanceUnit(exercise, model.unit) }

    var body: some View {
        // The dimmed look is inside this view, so what was dialled in is still there when the wrist comes up.
        Group {
            if dimmed { asleep } else if typeSize.isAccessibilitySize { ScrollView { main } } else { main }
        }
        .onChange(of: visible) { _, now in crownHere = now }
        .onChange(of: crown) { _, now in
            let n = Int(now.rounded())
            if n != notch { change(field, by: n - notch); notch = n }
        }
    }

    @ViewBuilder private var asleep: some View {
        if let watch, running {
            VStack(spacing: 6) {
                Text(exercise.name).font(.headline).lineLimit(2)
                clock(watch).font(.plate(.title2))
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)
        } else {
            DimmedSet(entry: entry, set: draft)
        }
    }
    private var draft: SetLog {
        var d = set
        d.reps = seconds
        d.distanceM = meters > 0 ? meters : nil
        return d
    }

    private var main: some View {
        VStack(spacing: 5) {
            EntryHeader(entry: entry)
            Text(caption).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 6) {
                box(.time)
                if Cardio.hasDistance(exercise) { box(.distance) }
            }
            .onAppear { crownHere = visible }
            .focusable()
            .focused($crownHere)
            .digitalCrownRotation($crown, from: -100_000, through: 100_000, by: 1, sensitivity: .medium, isContinuous: false, isHapticFeedbackEnabled: true)
            HStack(spacing: 6) {
                Button(action: toggle) { Image(systemName: running ? "pause.fill" : "play.fill") }
                    .buttonStyle(.secondary)
                    .accessibilityLabel(running ? "Pause stopwatch" : watch == nil ? "Start stopwatch" : "Resume stopwatch")
                Button("Log") { log() }.buttonStyle(.primary).disabled(!running && seconds <= 0 && meters <= 0)
            }
        }
    }
    /// The pace once there is one, else where you are and what you did last time.
    private var caption: String {
        if !running, let pace = Cardio.paceText(seconds: seconds, meters: meters, exercise, model.unit) {
            return "\(Cardio.kind(exercise) == .bike ? "Speed" : "Pace") \(pace)"
        }
        let position = WorkoutLogic.position(entry, set)
        guard let last = model.previousSet(entry, set) else { return position }
        return "\(position), last \(setText(last, exercise, model.unit))"
    }
    /// The system keeps this one counting, also with the wrist down.
    private func clock(_ w: CardioStopwatch) -> some View {
        Text(((w.startedAt ?? nowMs()) - w.banked * 1000).date, style: .timer).monospacedDigit()
    }

    private func box(_ f: Field) -> some View {
        let value: String = f == .time ? clockText(Double(seconds)) : numText(Cardio.fromMeters(meters, unit))
        return VStack(spacing: 0) {
            Group {
                if f == .time, let watch, running { clock(watch).multilineTextAlignment(.center) } else { Text(value).monospacedDigit() }
            }
            .font(.plate(.title2)).lineLimit(1).minimumScaleFactor(0.5)
            Text(f == .time ? "Time" : unit.rawValue).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, minHeight: 52)
        .background(WatchTheme.field, in: RoundedRectangle(cornerRadius: 10))
        .overlay { if field == f { RoundedRectangle(cornerRadius: 10).strokeBorder(.tint, lineWidth: 2) } }
        .contentShape(Rectangle())
        .onTapGesture { field = f; crownHere = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(f == .time ? "Time" : "Distance")
        .accessibilityValue(f == .time ? spokenTime(seconds) : "\(value) \(unit.spoken)")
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
        case .time:
            // Brushing the crown must not throw away a running time.
            guard !running else { return }
            let new = Cardio.nudge(seconds, by: n)
            model.clearStopwatch(set.id)
            typedSeconds = new
        case .distance:
            // Starting at last time's distance saves most of the turning.
            if meters <= 0, n > 0, let last = model.previousSet(entry, set)?.distanceM { typedMeters = last; return }
            let top: Double = unit == .m ? 99_999 : 999
            typedMeters = min(top, max(0, Cardio.fromMeters(meters, unit) + Double(n) * unit.step)) * unit.meters
        }
    }
    private func toggle() {
        if running {
            model.pauseStopwatch(set.id)
        } else {
            typedSeconds = nil
            model.startStopwatch(set.id)
            if Cardio.hasDistance(exercise) { field = .distance }
        }
    }
    private func log() {
        services.log(entry, set, weightKg: 0, reps: running ? max(1, seconds) : seconds, distanceM: meters)
    }
}
