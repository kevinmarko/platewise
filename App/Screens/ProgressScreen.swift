import SwiftUI
import PlatewiseKit

struct ProgressScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    @State private var summary = ProgressSummary()

    var body: some View {
        NavigationStack {
            List {
                Group {
                    ProgressRecoverySection()
                    if model.sessions.isEmpty {
                        empty
                    } else {
                        ProgressReviewSection()
                        ProgressVolumeSection(firstWeek: summary.firstWeek)
                        ProgressStrengthSection(lifts: summary.lifts)
                        ProgressWeeksSection(weeks: summary.weeks, goal: model.profile?.daysPerWeek ?? 3)
                        ProgressRecordsSection(records: summary.recent)
                    }
                    ProgressBodySection()
                }
                .listRowBackground(Theme.card)
            }
            .appScreen()
            .listStyle(.insetGrouped)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Progress")
            .navigationDestination(for: HistoryRoute.self) { route in SessionDetailView(id: route.id) }
        }
        .onChange(of: model.sessions, initial: true) { _, _ in rebuild() }
        .onChange(of: model.library) { _, _ in rebuild() }
        // A new week may have begun while the app was away.
        .onChange(of: scenePhase) { _, phase in if phase == .active { rebuild() } }
    }

    private func rebuild() { summary = ProgressSummary(model: model) }

    private var empty: some View {
        ContentUnavailableView {
            Label("Nothing to Chart Yet", systemImage: "chart.line.uptrend.xyaxis")
        } description: {
            Text("After your first workout you will see sets per muscle, your estimated 1-rep max for each lift, workouts per week and records.")
        } actions: {
            Button("Go to Today") { router.tab = .today }
                .buttonStyle(.primary)
        }
        .listRowSeparator(.hidden)
    }
}
