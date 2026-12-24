import PlatewiseKit
import SwiftUI

/// Swipe right for the controls, left for the list of exercises, as in Apple's Workout app.
struct WorkoutScreen: View {
    let active: Session
    @State private var page = Page.log
    enum Page: Hashable { case controls, log, exercises }

    var body: some View {
        TabView(selection: $page) {
            ControlsPage(active: active) { page = .log }.tag(Page.controls)
            LogPage(active: active, visible: page == .log).tag(Page.log)
            ExercisesPage(active: active) { page = .log }.tag(Page.exercises)
        }
        .tabViewStyle(.page)
    }
}

private struct ControlsPage: View {
    @Environment(AppModel.self) private var model
    @Environment(WatchServices.self) private var services
    let active: Session
    let close: () -> Void
    @State private var askFinish = false
    @State private var askDiscard = false
    @State private var howTo: HowToTarget?

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading) {
                    Text(active.startedAt.date, style: .timer).font(.plate(.title3)).monospacedDigit()
                    HeartRate()
                    if services.healthLost { Text("Apple Health stopped recording. Your sets are still saved.").font(.caption2).foregroundStyle(.secondary) }
                }
                .listRowBackground(Color.clear)
            }
            Section {
                Button { if model.unloggedSets > 0 { askFinish = true } else { services.finish() } } label: { Label("Finish", systemImage: "checkmark") }
                    .disabled(model.loggedSets == 0)
            }
            if let e = services.entry {
                Section { Button { howTo = HowToTarget(id: e.exerciseId) } label: { Label("How to do it", systemImage: "play.circle") } }
            }
            Section {
                if services.undoStep != nil { Button { services.undo(); close() } label: { Label("Undo", systemImage: "arrow.uturn.backward") } }
                if let e = services.entry {
                    Button { services.addSet(); close() } label: { Label("Add a set", systemImage: "plus") }
                    if WorkoutLogic.currentSet(e) != nil { Button { services.skipSet(); close() } label: { Label("Skip this set", systemImage: "forward.end") } }
                }
            }
            Section { Button(role: .destructive) { askDiscard = true } label: { Label("Discard workout", systemImage: "trash") } }
        }
        .sheet(item: $howTo) { target in HowToView(exerciseId: target.id) }
        .confirmationDialog("Finish workout?", isPresented: $askFinish, titleVisibility: .visible) {
            Button("Finish") { services.finish() }
            Button("Keep going", role: .cancel) {}
        } message: { Text("\(plural(model.unloggedSets, "set")) not logged will be left out.") }
        .confirmationDialog("Discard workout?", isPresented: $askDiscard, titleVisibility: .visible) {
            Button("Discard", role: .destructive) { services.discard() }
            Button("Keep going", role: .cancel) {}
        } message: { Text("Nothing from this workout is kept.") }
    }
}

/// Which exercise the steps sheet is for.
private struct HowToTarget: Identifiable { let id: String }

private struct ExercisesPage: View {
    @Environment(AppModel.self) private var model
    @Environment(WatchServices.self) private var services
    let active: Session
    let close: () -> Void
    @State private var adding = false

    var body: some View {
        List {
            ForEach(active.exercises) { e in
                Button { services.shownEntry = e.id; close() } label: { row(e) }
            }
            Button { adding = true } label: { Label("Add exercise", systemImage: "plus") }
        }
        .sheet(isPresented: $adding) { ExercisePicker { adding = false; close() } }
    }
    private func row(_ e: SessionExercise) -> some View {
        let done = e.sets.filter(\.done).count
        let all = !e.sets.isEmpty && done == e.sets.count
        return HStack {
            VStack(alignment: .leading) {
                Text(model.name(e.exerciseId))
                Text("\(done) of \(plural(e.sets.count, "set")) logged").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if all { Image(systemName: "checkmark").accessibilityHidden(true) }
        }
    }
}

struct ExercisePicker: View {
    @Environment(AppModel.self) private var model
    let done: () -> Void
    var body: some View {
        NavigationStack {
            List {
                if !model.recentExercises.isEmpty {
                    Section("Recent") { ForEach(model.recentExercises) { AddRow(exercise: $0, done: done) } }
                }
                Section("By muscle") {
                    ForEach(Muscle.allCases, id: \.self) { m in NavigationLink(m.label, value: m) }
                }
            }
            .navigationTitle("Add")
            .navigationDestination(for: Muscle.self) { m in
                List { ForEach(model.findExercises("", muscle: m)) { AddRow(exercise: $0, done: done) } }
                    .navigationTitle(m.label)
            }
        }
    }
}
private struct AddRow: View {
    @Environment(WatchServices.self) private var services
    let exercise: Exercise
    let done: () -> Void
    var body: some View { Button(exercise.name) { services.add(exercise); done() } }
}
