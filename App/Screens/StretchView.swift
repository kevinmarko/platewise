import SwiftUI
import PlatewiseKit
import AudioToolbox

/// "Warm up", under the start button on Today. It sits on the coloured band.
struct WarmUpButton: View {
    let day: RoutineDay?
    @Environment(AppModel.self) private var model
    @State private var showing: Bool = false

    var body: some View {
        // Nothing is suggested while the health answers say to see a clinician.
        if model.screening?.status != .refer {
            Button { showing = true } label: { label }
                .buttonStyle(.plain)
                .accessibilityHint("Opens a few gentle movements")
                .fullScreenCover(isPresented: $showing) {
                    StretchView(kind: .warmUp, muscles: model.stretchMuscles(today: day))
                }
        }
    }

    private var label: some View {
        Label("Warm up", systemImage: "figure.walk")
            .font(.headline)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 44)
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(lineWidth: 1.5) }
            .contentShape(Rectangle())
    }
}

/// "Cool down", on the summary of a finished workout.
struct CoolDownButton: View {
    let session: Session
    @Environment(AppModel.self) private var model
    @State private var showing: Bool = false

    var body: some View {
        if model.screening?.status != .refer {
            Button("Cool down") { showing = true }
                .buttonStyle(.secondary)
                .accessibilityHint("Opens a few still stretches")
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .fullScreenCover(isPresented: $showing) {
                    StretchView(kind: .coolDown, muscles: model.stretchMuscles(of: session))
                }
        }
    }
}

/// Choose a length, then follow the timer. Nothing here is saved to history.
struct StretchView: View {
    let kind: StretchKind
    let muscles: [Muscle: Double]
    @Environment(\.dismiss) private var dismiss
    @State private var minutes: Int = 5
    /// Set once Start is pressed.
    @State private var started: [StretchStep]?

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(kind.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                }
        }
    }

    @ViewBuilder private var content: some View {
        if let started {
            StretchPlayer(kind: kind, steps: started, onDone: { dismiss() })
        } else {
            setup
        }
    }

    private var setup: some View {
        let steps: [StretchStep] = StretchPicker.sequence(kind, muscles: muscles, minutes: minutes)
        return StretchSetup(kind: kind, forWorkout: !muscles.isEmpty, steps: steps, minutes: $minutes, onStart: { started = steps })
    }
}

private struct StretchSetup: View {
    let kind: StretchKind
    let forWorkout: Bool
    let steps: [StretchStep]
    @Binding var minutes: Int
    let onStart: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(intro)
                Text("Move only as far as is comfortable. Stop if anything hurts.").font(.subheadline)
                lengthPicker
                list
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Start", action: onStart)
                .buttonStyle(.primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Theme.background)
        }
    }

    private var intro: String {
        let muscles = forWorkout ? "the muscles in this workout" : "your whole body"
        return kind == .warmUp ? "A few gentle movements for \(muscles)." : "A few still stretches for \(muscles)."
    }

    private var lengthPicker: some View {
        Picker("Length", selection: $minutes) {
            ForEach(StretchPicker.lengths, id: \.self) { (n: Int) in
                Text("\(n) min").accessibilityLabel("\(n) minutes").tag(n)
            }
        }
        .pickerStyle(.segmented)
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(steps.filter { $0.side != .right }) { (step: StretchStep) in
                row(step)
                Divider()
            }
        }
    }

    private func row(_ step: StretchStep) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(step.stretch.name).font(.headline)
            Text("\(step.seconds) seconds\(step.side == nil ? "" : " each side")")
                .font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// The running timer. It reads the clock, so it is right again after the app has been in the background.
private struct StretchPlayer: View {
    let kind: StretchKind
    let onDone: () -> Void
    @Environment(AppModel.self) private var model
    @State private var timer: StretchTimer
    @State private var now: Millis = nowMs()
    @State private var changes: Int = 0

    init(kind: StretchKind, steps: [StretchStep], onDone: @escaping () -> Void) {
        self.kind = kind
        self.onDone = onDone
        _timer = State(initialValue: StretchTimer(steps: steps))
    }

    /// Changes at every new stretch, side or start, which is when to tap and speak.
    private struct Cue: Equatable { var index: Int; var gettingReady: Bool }
    private var cue: Cue {
        guard let p = timer.position(at: now) else { return Cue(index: timer.steps.count, gettingReady: false) }
        return Cue(index: p.index, gettingReady: p.gettingReady)
    }

    var body: some View {
        // The stack stays put when the last stretch ends, so the timer task and the tap carry on.
        ZStack { content }
            .task { await tick() }
            .onChange(of: cue) { _, _ in changed() }
            .onAppear { keepAwake(); say() }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
            .sensoryFeedback(.impact, trigger: changes)
            .accessibilityAction(.magicTap) { togglePause() }
    }

    @ViewBuilder private var content: some View {
        if let p = timer.position(at: now), timer.steps.indices.contains(p.index) {
            playing(p)
        } else {
            done
        }
    }

    private func playing(_ p: StretchTimer.Position) -> some View {
        let step: StretchStep = timer.steps[p.index]
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                band(step, p)
                details(step, p.index)
            }
        }
        .safeAreaInset(edge: .bottom) { controls }
    }

    private func band(_ step: StretchStep, _ p: StretchTimer.Position) -> some View {
        let seconds: Double = p.left.rounded(.up)
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(step.stretch.name).font(.plate(.title)).accessibilityAddTraits(.isHeader)
                if let side = step.side { Text(side.label).font(.headline) }
            }
            Text(state(p)).font(.headline)
            Text(clockText(seconds))
                .font(.system(size: 80, weight: .heavy).width(.expanded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityLabel("\(plural(Int(seconds), "second")) left")
                .accessibilityAddTraits(.updatesFrequently)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .padding([.horizontal, .top], 16)
    }

    private func state(_ p: StretchTimer.Position) -> String {
        if timer.isPaused { return "Paused" }
        if p.gettingReady { return "Get ready" }
        return kind == .warmUp ? "Keep moving" : "Hold"
    }

    private func details(_ step: StretchStep, _ index: Int) -> some View {
        let next: String = timer.steps.indices.contains(index + 1) ? "Next: \(timer.steps[index + 1].title)" : "Last one"
        return VStack(alignment: .leading, spacing: 16) {
            ForEach(step.stretch.lines, id: \.self) { (line: String) in Text(line).font(.title3) }
            ProgressView(value: timer.elapsed(at: now), total: Double(max(1, timer.total)))
                .accessibilityLabel("Time through the \(kind.noun)")
            Text(next).font(.headline)
            Text("Stop if anything hurts.").font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
    }

    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { backButton; pauseButton; skipButton }
            VStack(spacing: 8) { pauseButton; skipButton; backButton }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Theme.background)
    }
    private var backButton: some View {
        Button("Back") { timer.back(); refresh() }.buttonStyle(.secondary)
    }
    private var pauseButton: some View {
        Button(timer.isPaused ? "Resume" : "Pause", action: togglePause).buttonStyle(.primary)
    }
    private var skipButton: some View {
        Button("Skip") { timer.skip(); refresh() }.buttonStyle(.secondary)
    }

    private var done: some View {
        ScrollView {
            Text(kind.doneTitle).font(.plate(.largeTitle)).accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
                .padding(16)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Done", action: onDone)
                .buttonStyle(.primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Theme.background)
        }
    }

    // MARK: Actions

    private func tick() async {
        while !Task.isCancelled {
            refresh()
            // Every time round, because the workout screen underneath also sets this.
            keepAwake()
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
    }
    private func refresh() { now = nowMs() }
    private func togglePause() {
        if timer.isPaused { timer.resume() } else { timer.pause() }
        refresh()
        keepAwake()
    }
    private func changed() {
        changes += 1
        if model.profile?.sound == true { AudioServicesPlaySystemSound(1057) }
        say()
    }
    private func say() {
        AccessibilityNotification.Announcement(timer.announcement(timer.position(), kind: kind)).post()
    }
    private func keepAwake() {
        let running: Bool = !timer.isPaused && timer.position() != nil
        UIApplication.shared.isIdleTimerDisabled = running && model.profile?.keepAwake == true
    }
}
