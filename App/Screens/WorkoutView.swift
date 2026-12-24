import SwiftUI
import PlatewiseKit
import AudioToolbox

/// The workout in progress, full screen. Shows the summary once it is finished.
struct WorkoutView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    /// Finishing sets model.active to nil, so the summary is kept here.
    @State private var finished: Session?
    @State private var showFinish: Bool = false
    /// The workout last shown, to find its summary when it is finished on the Watch.
    @State private var shownId: String?

    var body: some View {
        content
            .sheet(isPresented: $showFinish) {
                WorkoutFinishSheet(onFinish: finish, onDiscard: discard)
            }
            .modifier(SaveErrorAlert())
            .modifier(RestAlert(enabled: finished == nil))
            .onAppear { keepAwake(); shownId = model.active?.id }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
            .onChange(of: scenePhase) { _, _ in keepAwake() }
            .onChange(of: finished?.id) { _, _ in keepAwake() }
            .onChange(of: model.active?.id) { _, id in
                if let id { shownId = id; return }
                showFinish = false
                if finished == nil { finished = endedElsewhere }
                if finished == nil { close() }
            }
    }

    @ViewBuilder private var content: some View {
        if let finished = finished ?? (model.active == nil ? endedElsewhere : nil) {
            WorkoutSummaryView(session: finished, onDone: close)
        } else if let session = model.active {
            WorkoutLogger(session: session, onMinimise: close, onFinish: { showFinish = true })
                .id(session.id)
        } else {
            Color(.systemBackground).onAppear { close() }
        }
    }

    private var endedElsewhere: Session? { shownId.flatMap { model.session($0) } }
    private func close() { router.showWorkout = false }
    private func keepAwake() {
        let wanted: Bool = model.profile?.keepAwake == true && finished == nil && scenePhase == .active
        UIApplication.shared.isIdleTimerDisabled = wanted
    }
    private func finish(_ fatigue: Int?, _ note: String) {
        showFinish = false
        finished = model.finishWorkout(fatigue: fatigue, note: note)
    }
    private func discard() {
        showFinish = false
        model.discardWorkout()
        close()
    }
}

/// Haptic and a short sound when rest ends while the app is in front. A notification covers the rest of the time.
private struct RestAlert: ViewModifier {
    let enabled: Bool
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var rang: Int = 0

    private struct Key: Equatable { var endsAt: Millis?; var active: Bool; var enabled: Bool }

    func body(content: Content) -> some View {
        let key = Key(endsAt: model.rest?.endsAt, active: scenePhase == .active, enabled: enabled)
        content
            .task(id: key) { await wait(key) }
            .sensoryFeedback(.warning, trigger: rang)
    }
    private func wait(_ key: Key) async {
        guard key.enabled, key.active, let endsAt = key.endsAt else { return }
        let left: Double = endsAt - nowMs()
        if left > 0 { try? await Task.sleep(nanoseconds: UInt64(left * 1_000_000)) }
        // Coming back long after the end is not news.
        guard !Task.isCancelled, nowMs() - endsAt < 1500 else { return }
        rang += 1
        if model.profile?.sound == true {
            SpeechReader.shared.makeRoom()
            AudioServicesPlaySystemSound(1057)
        }
    }
}

/// Slim bar above the tab bar while a workout is in progress.
struct WorkoutBar: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let session = model.active { ActiveWorkoutBar(session: session) }
            }
            .modifier(RestAlert(enabled: !router.showWorkout && model.active != nil))
    }
}

private struct ActiveWorkoutBar: View {
    let session: Session
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(\.plateAccent) private var accent

    var body: some View {
        Button { router.showWorkout = true } label: {
            HStack(spacing: 10) {
                Image(systemName: "timer")
                Text(session.name).lineLimit(1)
                Spacer(minLength: 8)
                time
            }
            .font(.headline)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(Theme.onAccent(accent))
            .background(Theme.plate(accent))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens your workout")
    }

    @ViewBuilder private var time: some View {
        if let rest = model.rest {
            TimelineView(.periodic(from: Date(), by: 0.5)) { context in
                Text(restText(rest, at: context.date)).monospacedDigit().lineLimit(1)
            }
        } else {
            Text(session.startedAt.date, style: .timer)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 90, alignment: .trailing)
        }
    }
    private func restText(_ rest: RestState, at date: Date) -> String {
        let now: Millis = date.ms
        return rest.isOver(at: now) ? "Rest over" : "Rest \(clockText(rest.left(at: now).rounded(.up)))"
    }
}
