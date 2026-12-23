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
            Label("No workouts yet", systemImage: "calendar")
        } description: {
            Text("After your first workout, its day is marked on a calendar here and every set is listed below.")
        } actions: {
            Button("Go to Today") { router.tab = .today }
                .buttonStyle(.borderedProminent)
        }
    }
    private var list: some View {
        List {
            HistoryCalendar(month: $month, byDay: summary.byDay, open: open)
                .listRowSeparator(.hidden)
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
