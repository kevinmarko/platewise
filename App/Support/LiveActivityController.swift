import ActivityKit
import Foundation
import PlatewiseKit

/// Keeps at most one Live Activity, for the workout in progress. Updates are queued so they always arrive in order.
@MainActor
final class LiveActivityController {
    typealias State = WorkoutActivityAttributes.ContentState
    private var activity: Activity<WorkoutActivityAttributes>?
    private var sent: State?
    private var queue: Task<Void, Never>?

    /// Starts or updates. Starting only works while the app is in front; if it fails, the next change or return to the app tries again.
    func show(_ session: Session, state: State, accent: Accent) {
        if let a = activity, a.attributes.sessionId != session.id { activity = nil; sent = nil }
        adopt(session.id)
        if let activity {
            // If the lifter swiped it away, updates are ignored by the system and we leave it at that.
            guard state != sent else { return }
            sent = state
            let content = content(state)
            enqueue { await activity.update(content) }
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            let attributes = WorkoutActivityAttributes(sessionId: session.id, workoutName: session.name, startedAt: session.startedAt.date, accent: accent.rawValue)
            activity = try? Activity.request(attributes: attributes, content: content(state), pushType: nil)
            sent = activity == nil ? nil : state
        }
    }
    func end() {
        activity = nil; sent = nil
        for a in Activity<WorkoutActivityAttributes>.activities { enqueue { await a.end(nil, dismissalPolicy: .immediate) } }
    }
    /// Waits until everything queued has reached the system.
    func settle() async { await queue?.value }

    /// After a relaunch, takes over this workout's activity and removes any other.
    private func adopt(_ sessionId: String) {
        for a in Activity<WorkoutActivityAttributes>.activities where a.id != activity?.id {
            let usable = a.activityState == .active || a.activityState == .stale
            if activity == nil && usable && a.attributes.sessionId == sessionId { activity = a; sent = nil }
            else { enqueue { await a.end(nil, dismissalPolicy: .immediate) } }
        }
    }
    private func content(_ s: State) -> ActivityContent<State> { ActivityContent(state: s, staleDate: s.restEnd) }
    private func enqueue(_ work: @escaping () async -> Void) {
        let before = queue
        queue = Task { await before?.value; await work() }
    }
}
