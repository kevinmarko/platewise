import SwiftUI
import Charts
import PlatewiseKit

/// How each exercise of one routine has moved since it was first done there.
struct RoutineProgressView: View {
    @Environment(AppModel.self) private var model
    @State private var picked: String?
    @State private var progress: RoutineProgress?

    private var routineId: String? {
        model.routine(picked)?.id
            ?? RoutineProgress.defaultRoutine(model.routines, sessions: model.sessions, activeId: model.profile?.activeRoutineId)
    }

    var body: some View {
        List {
            Group {
                if let id = routineId, let progress {
                    top(id, progress)
                    ForEach(progress.items) { item in RoutineExerciseSection(item: item) }
                } else if model.routines.isEmpty {
                    Text("You have no routines. Make one, do it twice, and you can see how each exercise has moved.")
                }
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .listStyle(.insetGrouped)
        .navigationTitle("Routine Progress")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: routineId, initial: true) { _, _ in rebuild() }
        .onChange(of: model.routines) { _, _ in rebuild() }
        .onChange(of: model.sessions) { _, _ in rebuild() }
        .onChange(of: model.library) { _, _ in rebuild() }
        .onChange(of: model.unit) { _, _ in rebuild() }
    }

    private func rebuild() {
        progress = model.routine(routineId).map {
            RoutineProgress(routine: $0, sessions: model.sessions, library: model.library, unit: model.unit, now: nowMs())
        }
    }

    private func top(_ id: String, _ progress: RoutineProgress) -> some View {
        Section {
            Picker("Routine", selection: Binding(get: { id }, set: { picked = $0 })) {
                ForEach(model.routines) { r in Text(r.name).tag(r.id) }
            }
            .pickerStyle(.menu)
            Text(progress.intro)
            if let note = progress.note {
                Text(note).font(.footnote).foregroundStyle(.secondary)
            }
            if progress.items.contains(where: { $0.metric == .estimate }) {
                Text("Estimates use your best set each workout. Sets over 12 reps count as 12.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct RoutineExerciseSection: View {
    let item: RoutineProgress.Item

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(item.sentences.indices, id: \.self) { i in
                    Text(item.sentences[i]).foregroundStyle(i == 0 ? Color.primary : Color.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            if item.points.count > 1 {
                VStack(alignment: .leading, spacing: 4) {
                    RoutineExerciseChart(item: item)
                    Text("\(item.measureName), in \(item.unitName).").font(.footnote).foregroundStyle(.secondary)
                }
            }
        } header: {
            ProgressHeading(text: item.name)
        }
    }
}

/// A small line, one point per workout. The dates are in the sentences above it.
private struct RoutineExerciseChart: View {
    let item: RoutineProgress.Item
    @Environment(\.plateAccent) private var accent

    var body: some View {
        Chart {
            ForEach(item.points) { p in
                LineMark(x: .value("Date", p.at.date), y: .value(item.measureName, p.value))
                    .foregroundStyle(Theme.mark(accent))
                    .accessibilityHidden(true)
                PointMark(x: .value("Date", p.at.date), y: .value(item.measureName, p.value))
                    .foregroundStyle(Theme.mark(accent))
                    .symbolSize(30)
                    .accessibilityLabel(p.day)
                    .accessibilityValue("\(numText(p.value)) \(item.unitName)")
            }
        }
        .chartXAxis(.hidden)
        .chartYScale(domain: ProgressText.domain(item.points.map(\.value)))
        .frame(height: 90)
        .accessibilityLabel("\(item.measureName) for \(item.name), in \(item.unitName)")
    }
}
