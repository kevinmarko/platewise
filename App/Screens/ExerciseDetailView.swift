import SwiftUI
import Charts
import PlatewiseKit

/// Exercise page: how to do it, cues, bests, trend, swaps. Push it inside a NavigationStack.
struct ExerciseDetailView: View {
    let id: String

    init(id: String) { self.id = id }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var editing = false
    @State private var asking = false
    @State private var clock = HowToClock()

    var body: some View {
        Group {
            if let exercise = model.exercise(id) {
                page(exercise)
            } else {
                ContentUnavailableView("Exercise not found", systemImage: "dumbbell")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        // On the page, not the button: a list row "disappears" just by scrolling away.
        .onDisappear { SpeechReader.shared.stop(id) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { SpeechReader.shared.stop(id) }
        }
    }

    private func page(_ exercise: Exercise) -> some View {
        let history = self.history
        let guide = HowToLibrary.guide(for: exercise.id)
        let template = MovementLibrary.shared.template(for: exercise.id)
        let walkthrough = guide.map { HowToWalkthrough(guide: $0, template: template) }
        return List {
            Group {
                Section {
                    Text(exercise.name).font(.plate(.title2)).accessibilityAddTraits(.isHeader)
                    if let walkthrough, let template {
                        HowToPlayer(exerciseId: exercise.id, walkthrough: walkthrough, template: template, clock: $clock)
                    } else if MovementView.hasDrawing(exercise.id) {
                        MovementView(exerciseId: exercise.id)
                    }
                    ListenButton(id: exercise.id, lines: HowToSpeech.lines(name: exercise.name, guide: guide, template: template, cues: exercise.cues))
                }
                if let guide, let walkthrough { howTo(guide, walkthrough, playable: template != nil) }
                facts(exercise)
                if !exercise.cues.isEmpty {
                    Section("Cues") {
                        ForEach(Array(exercise.cues.enumerated()), id: \.offset) { item in Text(item.element) }
                    }
                }
                bests(exercise)
                ExerciseTrend(exercise: exercise, history: history)
                if !history.isEmpty {
                    Section("Last Workouts") {
                        ForEach(history.prefix(5)) { item in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(dayText(item.at)).font(.headline)
                                Text(item.sets.map { setText($0, exercise) }.joined(separator: "; "))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                similar(exercise)
                if exercise.custom == true { own(exercise) }
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .toolbar {
            if exercise.custom == true {
                ToolbarItem(placement: .primaryAction) { Button("Edit") { editing = true } }
            }
        }
        .sheet(isPresented: $editing) {
            NavigationStack {
                CustomExerciseForm(editing: exercise) { _ in editing = false }
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { editing = false } } }
            }
        }
    }

    /// Every step written out, then what tends to go wrong. With a drawing, tapping a step shows it.
    @ViewBuilder private func howTo(_ guide: HowToGuide, _ walkthrough: HowToWalkthrough, playable: Bool) -> some View {
        Section("Step by step") {
            ForEach(walkthrough.chapters) { chapter in
                if playable {
                    Button { clock.show(chapter.id, of: walkthrough) } label: { step(chapter) }
                        .foregroundStyle(Color.primary)
                        .accessibilityHint("Shows this step in the drawing")
                } else {
                    step(chapter)
                }
            }
        }
        Section("Watch out for") {
            ForEach(guide.mistakes, id: \.self) { Text($0) }
        }
    }
    private func step(_ chapter: HowToChapter) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(chapter.title).font(.subheadline).foregroundStyle(.secondary)
            Text(chapter.text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func facts(_ exercise: Exercise) -> some View {
        Section {
            if !exercise.primary.isEmpty { fact("Main muscles", exercise.primary.map(\.label).joined(separator: ", ")) }
            if !exercise.secondary.isEmpty { fact("Also works", exercise.secondary.map(\.label).joined(separator: ", ")) }
            if !(exercise.primary + exercise.secondary).isEmpty { MuscleMapView(primary: exercise.primary, secondary: exercise.secondary) }
            fact("Equipment", exercise.equipment.isEmpty ? "No equipment" : exercise.equipment.map(\.label).joined(separator: ", "))
            if exercise.isCardio {
                fact("Movement", "Cardio")
                fact("Logged with", Cardio.hasDistance(exercise) ? "Time, and distance if you like" : "Time")
            } else {
                fact("Movement", exercise.pattern.label)
                fact("Weight entry", loadingText(exercise.loading))
            }
        }
    }
    private func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.subheadline).foregroundStyle(.secondary)
            Text(value)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Numbers

    /// Workouts with at least one hard set of this exercise, newest first.
    private var history: [ExerciseHistory] {
        model.sessions.compactMap { s -> ExerciseHistory? in
            let sets = s.exercises.filter { $0.exerciseId == id }.flatMap { $0.sets.filter { Coach.isHardSet($0) } }
            return sets.isEmpty ? nil : ExerciseHistory(id: s.id, at: s.startedAt, sets: sets)
        }
    }

    private func bests(_ exercise: Exercise) -> some View {
        // Only workouts with this exercise: this runs on every redraw, also when opened during a workout.
        let mine = model.sessions.filter { s in s.exercises.contains { $0.exerciseId == id } }
        let records = Coach.currentBests(mine, library: model.library).filter { $0.exerciseId == id }
        return Section("Your Best") {
            if records.isEmpty {
                Text("Log a set and your best numbers show up here.").foregroundStyle(.secondary)
            }
            ForEach(records, id: \.self) { record in
                VStack(alignment: .leading, spacing: 2) {
                    Text(title(record.kind, exercise)).font(.subheadline)
                    Text(value(record, exercise)).font(.plate(.title2)).monospacedDigit()
                    Text(source(record, exercise)).font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func title(_ kind: PersonalRecord.Kind, _ exercise: Exercise) -> String {
        switch kind {
        case .e1rm: "Estimated 1-rep max"
        case .weight: exercise.loading == .bodyweight ? "Most added weight" : "Heaviest weight"
        case .reps: exercise.isCardio ? "Longest" : exercise.measure == .seconds ? "Longest set" : "Most reps"
        case .distance: "Farthest"
        }
    }
    private func value(_ record: PersonalRecord, _ exercise: Exercise) -> String {
        switch record.kind {
        case .distance: Cardio.distanceText(record.value, Cardio.distanceUnit(exercise, model.unit))
        case .reps: exercise.isCardio ? clockText(record.value) : amountText(Int(record.value), exercise)
        case .e1rm, .weight: weightText(record.value, model.unit)
        }
    }
    private func source(_ record: PersonalRecord, _ exercise: Exercise) -> String {
        let when = dayText(record.at)
        switch record.kind {
        case .e1rm: return "From \(weightText(record.weightKg, model.unit)) for \(amountText(record.reps, exercise)), \(when)"
        case .weight: return "\(amountText(record.reps, exercise)), \(when)"
        case .distance: return record.reps > 0 ? "In \(clockText(Double(record.reps))), \(when)" : when
        case .reps: return record.weightKg > 0 ? "At \(weightText(record.weightKg, model.unit)), \(when)" : when
        }
    }

    private func setText(_ set: SetLog, _ exercise: Exercise) -> String {
        if exercise.isCardio { return Cardio.setText(seconds: set.reps, meters: set.distanceM, exercise, model.unit, pace: true) }
        if set.weightKg == 0 { return amountText(set.reps, exercise) }
        let extra = exercise.loading == .perHand ? " each hand" : exercise.loading == .bodyweight ? " added" : ""
        return "\(weightText(set.weightKg, model.unit))\(extra) for \(amountText(set.reps, exercise))"
    }

    // MARK: Similar and custom

    @ViewBuilder private func similar(_ exercise: Exercise) -> some View {
        if let profile = model.profile {
            let options = Coach.substitutes(for: exercise, library: model.library, profile: profile)
            if !options.isEmpty {
                Section("Similar Exercises") {
                    ForEach(options, id: \.exercise.id) { option in
                        NavigationLink {
                            ExerciseDetailView(id: option.exercise.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(option.exercise.name)
                                Text(option.why).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }

    private func own(_ exercise: Exercise) -> some View {
        Section("Your exercise") {
            if model.isUsed(id) {
                Text("You can\u{2019}t delete this one because it is in your routines or your workout log. Deleting it would leave gaps there.")
                    .foregroundStyle(.secondary)
            } else {
                Button("Delete Exercise", role: .destructive) { asking = true }
                    .confirmationDialog("Delete \(exercise.name)?", isPresented: $asking, titleVisibility: .visible) {
                        Button("Delete Exercise", role: .destructive) {
                            if model.deleteCustomExercise(id) { dismiss() }
                        }
                    }
            }
        }
    }

    private func loadingText(_ loading: Loading) -> String {
        switch loading {
        case .barbell: "Barbell with plates"
        case .perHand: "Weight in each hand"
        case .stack: "Machine or cable stack"
        case .bodyweight: "Bodyweight, plus any added weight"
        case .single: "One weight"
        }
    }
}

/// Reads the how-to aloud, or stops. Left out with VoiceOver, which reads the page itself and would talk over it.
private struct ListenButton: View {
    let id: String
    let lines: [String]
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        if !voiceOver && !lines.isEmpty { button }
    }
    private var button: some View {
        let reading = SpeechReader.shared.reading == id
        return Button {
            if reading { SpeechReader.shared.stop(id) } else { SpeechReader.shared.read(id, lines: lines) }
        } label: {
            Label(reading ? "Stop" : "Listen", systemImage: reading ? "stop.fill" : "speaker.wave.2.fill")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
    }
}

private struct ExerciseHistory: Identifiable {
    let id: String
    let at: Millis
    let sets: [SetLog]
}

private func amountText(_ n: Int, _ exercise: Exercise) -> String {
    exercise.measure == .seconds ? plural(n, "second") : plural(n, "rep")
}
private func dayText(_ at: Millis) -> String { at.date.formatted(date: .abbreviated, time: .omitted) }

private struct ExerciseTrendPoint: Identifiable {
    let id: String
    let date: Date
    let value: Double
}

/// Estimated 1RM where it means something; otherwise the best set (most reps or longest).
private struct ExerciseTrend: View {
    let exercise: Exercise
    let history: [ExerciseHistory]
    @Environment(AppModel.self) private var model
    @Environment(\.plateAccent) private var accent

    private var estimated: [ExerciseTrendPoint] {
        guard Coach.hasOneRepMax(exercise) else { return [] }
        return points { set in
            guard set.weightKg > 0, let kg = Coach.e1rm(weightKg: set.weightKg, reps: set.reps) else { return nil }
            return fromKg(kg, model.unit)
        }
    }
    private func points(_ pick: (SetLog) -> Double?) -> [ExerciseTrendPoint] {
        history.reversed().compactMap { item -> ExerciseTrendPoint? in
            guard let best = item.sets.compactMap(pick).filter({ $0 > 0 }).max() else { return nil }
            return ExerciseTrendPoint(id: item.id, date: item.at.date, value: best)
        }
    }

    var body: some View {
        let est = estimated
        let data = est.isEmpty ? points { exercise.isCardio ? (Double($0.reps) / 6).rounded() / 10 : Double($0.reps) } : est
        let what = !est.isEmpty ? "Estimated 1-rep max" : exercise.isCardio ? "Longest time" : exercise.measure == .seconds ? "Longest set" : "Most reps in a set"
        let unitName = !est.isEmpty ? model.unit.rawValue : exercise.isCardio ? "minutes" : exercise.measure == .seconds ? "seconds" : "reps"
        if let first = data.first, let last = data.last {
            Section("Over time") {
                Text(sentence(what, unitName, first, last, count: data.count)).font(.subheadline)
                if data.count > 1 {
                    Chart(data) { point in
                        LineMark(x: .value("Date", point.date), y: .value(what, point.value))
                            .foregroundStyle(Theme.mark(accent))
                        PointMark(x: .value("Date", point.date), y: .value(what, point.value))
                            .foregroundStyle(Theme.mark(accent))
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 180)
                    .accessibilityLabel("\(what) by workout, in \(unitName)")
                }
            }
        }
    }

    private func sentence(_ what: String, _ unitName: String, _ first: ExerciseTrendPoint, _ last: ExerciseTrendPoint, count: Int) -> String {
        let from = "\(numText(first.value)) \(unitName) on \(dayText(first.date.ms))"
        if count == 1 { return "\(what): \(from). A line appears after your next workout." }
        return "\(what) went from \(from) to \(numText(last.value)) \(unitName) on \(dayText(last.date.ms))."
    }
}
