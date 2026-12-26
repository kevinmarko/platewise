import PlatewiseKit
import SwiftUI

/// Before the first sync.
struct SetupView: View {
    @Environment(WatchServices.self) private var services
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Set up on your iPhone").font(.headline)
                Text("Open Platewise on your iPhone and answer the first questions. Your routines then show up here.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("Check again") { services.askForData() }.buttonStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
        }
    }
}

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(WatchServices.self) private var services

    var body: some View {
        NavigationStack {
            List {
                if let r = model.todayRoutine, let day = RoutineLogic.nextDay(r, sessions: model.sessions), !day.exercises.isEmpty {
                    Section("Next workout") { StartRow(routine: r, day: day) }
                }
                Section("Routines") {
                    if model.routines.isEmpty { Text("Make a routine on your iPhone.").font(.footnote).foregroundStyle(.secondary) }
                    ForEach(model.routines) { r in
                        NavigationLink(value: r.id) {
                            VStack(alignment: .leading) {
                                Text(r.name)
                                Text(plural(r.days.count, "workout")).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section { Button { services.startEmpty() } label: { Label("Empty workout", systemImage: "plus") } }
            }
            .navigationTitle("Platewise")
            .navigationDestination(for: String.self) { RoutineView(id: $0) }
        }
    }
}

private struct RoutineView: View {
    @Environment(AppModel.self) private var model
    let id: String
    var body: some View {
        List {
            if let r = model.routine(id) {
                ForEach(r.days) { day in StartRow(routine: r, day: day) }
            } else {
                Text("This routine was deleted.")
            }
        }
        .navigationTitle(model.routine(id)?.name ?? "")
    }
}

private struct StartRow: View {
    @Environment(WatchServices.self) private var services
    @Environment(\.plateAccent) private var accent
    let routine: Routine
    let day: RoutineDay
    var body: some View {
        Button { services.start(routine: routine.id, day: day.id) } label: {
            HStack {
                VStack(alignment: .leading) {
                    Text(routine.title(of: day)).font(.headline)
                    Text(plural(day.exercises.count, "exercise")).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                Image(systemName: "play.circle.fill").font(.title2).foregroundStyle(WatchTheme.plate(accent))
            }
        }
        .disabled(day.exercises.isEmpty)
        .accessibilityLabel("Start \(routine.title(of: day)), \(plural(day.exercises.count, "exercise"))")
    }
}

struct SummaryView: View {
    @Environment(AppModel.self) private var model
    @Environment(WatchServices.self) private var services
    let session: Session

    var body: some View {
        let t = model.totals(session)
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(session.name).font(.headline)
                row("Time", clockText(((session.endedAt ?? session.startedAt) - session.startedAt) / 1000))
                row("Sets", "\(t.sets)")
                if let cardio = model.cardioTotals(session) { row("Cardio", Cardio.totalsText(cardio, model.unit)) }
                if t.volumeKg > 0 { row("Total weight", weightText(t.volumeKg, model.unit)) }
                ForEach(Array((session.review ?? []).prefix(3).enumerated()), id: \.offset) { _, note in
                    Text(note.text).font(.footnote).foregroundStyle(.secondary)
                }
                Label(services.unsent.contains(session.id) ? "Goes to your iPhone when it is near" : "On your iPhone", systemImage: services.unsent.contains(session.id) ? "iphone.slash" : "iphone")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("Done") { services.summary = nil }.buttonStyle(.primary).padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
        }
    }
    private func row(_ name: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.plate(.title3)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
        }
        .accessibilityElement(children: .combine)
    }
}
