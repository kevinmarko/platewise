import SwiftUI
import PlatewiseKit

struct HistoryView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @State private var summary = HistorySummary()
    @State private var month = Calendar.current.dateInterval(of: .month, for: Date())?.start ?? Date()
    @State private var path: [HistoryRoute] = []
    @State private var choices: [HistorySummary.Row] = []
    @State private var choosing = false

    var body: some View {
        NavigationStack(path: $path) {
            content
                .navigationTitle("History")
                .navigationDestination(for: HistoryRoute.self) { route in SessionDetailView(id: route.id) }
        }
        .onChange(of: model.sessions, initial: true) { _, _ in summary = HistorySummary(model: model) }
        .onChange(of: model.library) { _, _ in summary = HistorySummary(model: model) }
    }

    @ViewBuilder private var content: some View {
        if model.sessions.isEmpty { empty } else { list }
    }
    private var empty: some View {
        ContentUnavailableView {
            Label("No Workouts Yet", systemImage: "calendar")
        } description: {
            Text("After your first workout, its day is marked on a calendar here and every set is listed below.")
        } actions: {
            Button("Go to Today") { router.tab = .today }
                .buttonStyle(.primary)
        }
    }
    private var list: some View {
        List {
            Group {
                HistoryCalendar(month: $month, byDay: summary.byDay, open: open)
                    .listRowSeparator(.hidden)
                HistoryMonthStats(month: month, rows: summary.months.first { $0.id == month }?.rows ?? [])
                ForEach(summary.months) { group in
                    Section {
                        ForEach(group.rows) { row in
                            NavigationLink(value: HistoryRoute(id: row.id)) { HistoryRow(row: row) }
                        }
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
        }
    }
    private func open(_ rows: [HistorySummary.Row]) {
        if rows.count == 1 {
            path.append(HistoryRoute(id: rows[0].id))
        } else {
            choices = rows
            choosing = true
        }
    }
}

/// The shown month as two big numbers, each said again as a sentence.
private struct HistoryMonthStats: View {
    let month: Date
    let rows: [HistorySummary.Row]
    @Environment(\.plateAccent) private var accent

    private var name: String { month.formatted(.dateTime.month(.wide)) }

    var body: some View {
        if rows.isEmpty {
            Text("No workouts in \(name).").foregroundStyle(.secondary)
        } else {
            let minutes = rows.reduce(0) { $0 + $1.minutes }
            VStack(alignment: .leading, spacing: 8) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 32) { stats(minutes) }
                    VStack(alignment: .leading, spacing: 8) { stats(minutes) }
                }
                Text("You worked out \(rows.count == 1 ? "once" : "\(rows.count) times") in \(name).")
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
