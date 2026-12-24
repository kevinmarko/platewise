import SwiftUI
import PlatewiseKit

struct HistoryView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(PhoneServices.self) private var services
    @Environment(\.scenePhase) private var scenePhase
    @State private var summary = HistorySummary()
    /// The Platewise rows merged with workouts from Apple Health.
    @State private var timeline = HistoryTimeline()
    @State private var rowsByID: [String: HistorySummary.Row] = [:]
    @State private var month = Calendar.current.dateInterval(of: .month, for: Date())?.start ?? Date()
    @State private var path = NavigationPath()
    @State private var choices: [HistorySummary.Row] = []
    @State private var healthChoices: [ExternalWorkout] = []
    @State private var choosing = false

    var body: some View {
        NavigationStack(path: $path) {
            content
                .navigationTitle("History")
                .navigationDestination(for: HistoryRoute.self) { route in SessionDetailView(id: route.id) }
                .navigationDestination(for: ExternalWorkout.self) { workout in HealthWorkoutView(workout: workout) }
        }
        .onChange(of: model.sessions, initial: true) { _, _ in rebuild() }
        .onChange(of: model.library) { _, _ in rebuild() }
        .onChange(of: services.healthWorkouts.workouts) { _, _ in merge() }
        // Asked again each time, because other apps may have recorded something since.
        .task(id: scenePhase) { if scenePhase == .active { await services.healthWorkouts.load() } }
    }

    private func rebuild() {
        summary = HistorySummary(model: model)
        merge()
    }
    private func merge() {
        let rows = summary.months.flatMap { $0.rows }
        rowsByID = Dictionary(rows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        timeline = HistoryTimeline(logged: rows.map { (id: $0.id, start: $0.startedAt.date) }, health: services.healthWorkouts.workouts)
    }

    @ViewBuilder private var content: some View {
        if model.sessions.isEmpty && services.healthWorkouts.workouts.isEmpty { empty } else { list }
    }
    private var empty: some View {
        ContentUnavailableView {
            Label("No Workouts Yet", systemImage: "calendar")
        } description: {
            Text("After your first workout, its day is marked on a calendar here and every set is listed below.")
            if services.healthWorkouts.foundNothing { Text(HealthWorkouts.nothingFound) }
        } actions: {
            Button("Go to Today") { router.tab = .today }
                .buttonStyle(.primary)
        }
    }
    private var list: some View {
        List {
            Group {
                HistoryCalendar(month: $month, byDay: summary.byDay, health: timeline.healthByDay, open: open)
                    .listRowSeparator(.hidden)
                HistoryMonthStats(month: month, rows: summary.months.first { $0.id == month }?.rows ?? [],
                                  health: timeline.months.first { $0.id == month }?.healthCount ?? 0)
                ForEach(timeline.months) { group in
                    Section {
                        ForEach(group.entries) { entry in entryRow(entry) }
                    } header: {
                        Text(HistoryText.month(group.id)).font(.plate(.headline)).foregroundStyle(Color.primary)
                    }
                }
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .listStyle(.insetGrouped)
        .confirmationDialog("Which workout?", isPresented: $choosing, titleVisibility: .visible) {
            ForEach(choices) { row in
                Button("\(row.name), \(row.startedAt.date.formatted(date: .omitted, time: .shortened))") {
                    path.append(HistoryRoute(id: row.id))
                }
            }
            ForEach(healthChoices) { workout in
                Button("\(workout.title), \(workout.start.formatted(date: .omitted, time: .shortened)), Apple Health") {
                    path.append(workout)
                }
            }
        }
    }
    @ViewBuilder private func entryRow(_ entry: HistoryTimeline.Entry) -> some View {
        switch entry {
        case .logged(let id, _):
            if let row = rowsByID[id] {
                NavigationLink(value: HistoryRoute(id: row.id)) { HistoryRow(row: row) }
            }
        case .health(let workout):
            NavigationLink(value: workout) { HealthWorkoutRow(workout: workout) }
        }
    }
    private func open(_ rows: [HistorySummary.Row], _ others: [ExternalWorkout]) {
        if rows.count == 1 && others.isEmpty {
            path.append(HistoryRoute(id: rows[0].id))
        } else if rows.isEmpty && others.count == 1 {
            path.append(others[0])
        } else {
            choices = rows
            healthChoices = others
            choosing = true
        }
    }
}

/// The shown month as two big numbers, each said again as a sentence.
private struct HistoryMonthStats: View {
    let month: Date
    let rows: [HistorySummary.Row]
    /// Workouts from Apple Health this month. They are named but not added to the numbers.
    let health: Int
    @Environment(\.plateAccent) private var accent

    private var name: String { month.formatted(.dateTime.month(.wide)) }

    var body: some View {
        if rows.isEmpty {
            Text(health == 0 ? "No workouts in \(name)." : "No Platewise workouts in \(name). \(health) from Apple Health.").foregroundStyle(.secondary)
        } else {
            let minutes = rows.reduce(0) { $0 + $1.minutes }
            VStack(alignment: .leading, spacing: 8) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 32) { stats(minutes) }
                    VStack(alignment: .leading, spacing: 8) { stats(minutes) }
                }
                Text("You worked out \(rows.count == 1 ? "once" : "\(rows.count) times") in \(name).\(health == 0 ? "" : " Plus \(health) from Apple Health.")")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder private func stats(_ minutes: Int) -> some View {
        stat("Workouts", rows.count, Theme.mark(accent))
        stat("Minutes", minutes, Theme.ring)
    }
    private func stat(_ title: String, _ value: Int, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.subheadline.weight(.semibold))
            Text(value.formatted()).font(.plate(.largeTitle)).monospacedDigit().foregroundStyle(color).fixedSize()
        }
    }
}

struct HistoryRow: View {
    let row: HistorySummary.Row

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(row.name).font(.headline)
                if row.watch {
                    Image(systemName: "applewatch").foregroundStyle(.secondary).accessibilityLabel("Logged on Apple Watch")
                }
            }
            Text(HistoryText.day(row.startedAt)).font(.subheadline).foregroundStyle(.secondary)
            Text(row.detail).font(.subheadline).foregroundStyle(.secondary)
            if row.records > 0 {
                Label(plural(row.records, "record"), systemImage: "trophy").font(.subheadline.weight(.semibold))
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
