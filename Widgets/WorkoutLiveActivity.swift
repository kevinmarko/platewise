import ActivityKit
import AppIntents
import PlatewiseKit
import SwiftUI
import WidgetKit

struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            LockScreenView(name: context.attributes.workoutName, state: context.state, phase: RestPhase(context.state, stale: context.isStale), color: plateColor(context.attributes.accent))
        } dynamicIsland: { context in
            island(context)
        }
    }

    private func island(_ context: ActivityViewContext<WorkoutActivityAttributes>) -> DynamicIsland {
        let state = context.state
        let phase = RestPhase(state, stale: context.isStale)
        let color = plateColor(context.attributes.accent)
        return DynamicIsland {
            DynamicIslandExpandedRegion(.leading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.position).font(.subheadline).foregroundStyle(.secondary)
                    Text(state.target).font(.headline)
                }
                .padding(.leading, 4)
            }
            DynamicIslandExpandedRegion(.trailing) {
                RestClock(phase: phase, font: numberFont(.title2), width: 90)
            }
            DynamicIslandExpandedRegion(.bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(state.exercise).font(.headline).lineLimit(1)
                    RestControls(phase: phase, color: color)
                }
                .padding(.horizontal, 4)
            }
        } compactLeading: {
            Image(systemName: "dumbbell.fill").foregroundStyle(color)
        } compactTrailing: {
            if case .none = phase { Text(state.count).monospacedDigit() } else { RestClock(phase: phase, font: .body.weight(.semibold), width: 46) }
        } minimal: {
            if case .running = phase { RestClock(phase: phase, font: .caption2.weight(.semibold), width: 36) } else { Image(systemName: "dumbbell.fill").foregroundStyle(color) }
        }
        .keylineTint(color)
    }
}

/// The app sleeps in the background, so it cannot say when a rest ends. staleDate is set to the end of the rest and the
/// system then redraws with isStale. Every layout also reads correctly if that redraw is late: 0:00 above the next set.
private enum RestPhase {
    case none, running(ClosedRange<Date>), over
    init(_ s: WorkoutActivityAttributes.ContentState, stale: Bool) {
        guard let start = s.restStart, let end = s.restEnd else { self = .none; return }
        self = stale || end <= Date() || start >= end ? .over : .running(start...end)
    }
}

private struct LockScreenView: View {
    let name: String
    let state: WorkoutActivityAttributes.ContentState
    let phase: RestPhase
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(caption).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    Text(state.exercise).font(.headline).lineLimit(2).minimumScaleFactor(0.8)
                    if !detail.isEmpty { Text(detail).font(.subheadline).lineLimit(1).minimumScaleFactor(0.8) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                RestClock(phase: phase, font: numberFont(.largeTitle), width: 122)
            }
            RestControls(phase: phase, color: color)
        }
        .padding(16)
    }
    private var caption: String {
        switch phase {
        case .none: name
        case .running, .over: "Next up"
        }
    }
    private var detail: String { [state.position, state.target].filter { !$0.isEmpty }.joined(separator: ", ") }
}

/// The countdown, "Rest over", or nothing.
private struct RestClock: View {
    let phase: RestPhase
    let font: Font
    let width: CGFloat
    var body: some View {
        switch phase {
        case .none:
            EmptyView()
        case .running(let range):
            // Timer text takes all the width it can get, so it needs a fixed one.
            Text(timerInterval: range, countsDown: true)
                .font(font)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: width, alignment: .trailing)
        case .over:
            Text(width < 60 ? "Go" : "Rest over")
                .font(width < 60 ? font : .headline)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: width, alignment: .trailing)
                .accessibilityLabel("Rest over")
        }
    }
}

private struct RestControls: View {
    let phase: RestPhase
    let color: Color
    var body: some View {
        if case .running(let range) = phase {
            VStack(spacing: 10) {
                ProgressView(timerInterval: range, countsDown: true, label: { EmptyView() }, currentValueLabel: { EmptyView() })
                    .tint(color)
                    .accessibilityHidden(true)
                HStack(spacing: 10) {
                    Button(intent: AddRestIntent()) { label("+15 s") }
                        .accessibilityLabel("Add 15 seconds of rest")
                    Button(intent: SkipRestIntent()) { label("Skip") }
                        .accessibilityLabel("Skip rest")
                }
                .buttonStyle(.bordered)
                .tint(.primary)
            }
        }
    }
    private func label(_ text: String) -> some View { Text(text).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity) }
}

private func numberFont(_ style: Font.TextStyle) -> Font { .system(style, design: .default).weight(.bold) }

/// Theme.plate from the app, brightened: the Dynamic Island is always black and Theme is not part of this target.
private func plateColor(_ raw: String) -> Color {
    switch Accent(rawValue: raw) ?? .lime {
    case .lime: Color(red: 0.643, green: 0.949, blue: 0.039)
    case .red: Color(red: 0.90, green: 0.20, blue: 0.28)
    case .blue: Color(red: 0.30, green: 0.55, blue: 0.95)
    case .green: Color(red: 0.16, green: 0.65, blue: 0.40)
    case .yellow: Color(red: 0.96, green: 0.74, blue: 0.04)
    }
}
