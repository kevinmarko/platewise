import HealthKit
import PlatewiseKit
import SwiftUI
import WatchKit

@main
struct PlatewiseWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchDelegate.self) private var delegate
    @State private var services = WatchServices.shared

    var body: some Scene {
        WindowGroup {
            WatchRoot()
                .environment(services)
                .environment(services.model)
        }
        // The iPhone sent something while the app was closed.
        .backgroundTask(.watchConnectivity) { await WatchServices.shared.finishDelivery() }
    }
}

final class WatchDelegate: NSObject, WKApplicationDelegate {
    func applicationDidFinishLaunching() { WatchServices.shared.start() }
    /// The iPhone opened this app because a workout started there (a setting, off at first).
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) { WatchServices.shared.openedByPhone() }
    /// Called when the app comes back after crashing during a workout.
    func handleActiveWorkoutRecovery() { WatchServices.shared.recover() }
}

struct WatchRoot: View {
    @Environment(AppModel.self) private var model
    @Environment(WatchServices.self) private var services
    @Environment(\.scenePhase) private var phase

    var body: some View {
        let accent = model.profile?.accent ?? .lime
        content
            .tint(WatchTheme.plate(accent))
            .environment(\.plateAccent, accent)
            .onChange(of: phase, initial: true) { _, now in if now == .active { services.becameActive() } else if now == .background { services.leftScreen() } }
            .alert(services.problem ?? "", isPresented: Binding(get: { services.problem != nil }, set: { if !$0 { services.problem = nil } })) {
                Button("OK") { services.problem = nil }
            }
    }
    @ViewBuilder private var content: some View {
        if let active = model.active {
            WorkoutScreen(active: active)
        } else if let done = services.summary {
            SummaryView(session: done)
        } else if model.profile == nil {
            SetupView()
        } else {
            HomeView()
        }
    }
}
