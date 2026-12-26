import SwiftUI
import PlatewiseKit

/// The workout ideas in one group. Push it inside a NavigationStack.
struct IdeaListView: View {
    let group: IdeaGroup

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(IdeaLibrary.ideas(in: group)) { (idea: WorkoutIdea) in
                    NavigationLink {
                        IdeaDetailView(idea: idea)
                    } label: {
                        row(idea)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .appScreen()
        .navigationTitle(group.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ idea: WorkoutIdea) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(idea.name).font(.plate(.title3))
            Text(idea.summary).font(.subheadline)
            Text(ideaLength(idea)).font(.subheadline).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.leading)
        .card()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private func ideaLength(_ idea: WorkoutIdea) -> String {
    let often = idea.days.count == 1 ? "One workout" : "\(idea.days.count) days a week"
    return "\(often), about \(idea.minutes) minutes"
}

/// One idea: what is in it, why, and a button that makes it a routine of your own.
struct IdeaDetailView: View {
    let idea: WorkoutIdea

    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var askHealth = false
    @State private var showReadyMade = false
    @State private var addedId: String?

    private var gate: IdeaGate { model.profile.map { IdeaLibrary.gate($0) } ?? .askHealth }
    private var added: Routine? { model.routine(addedId) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(idea.name).font(.plate(.title2)).accessibilityAddTraits(.isHeader)
                Text(idea.summary)
                Text(ideaLength(idea)).font(.subheadline).foregroundStyle(.secondary)
                healthNote
                fitNote
                reasons
                ForEach(Array(idea.routine(now: 0).days.enumerated()), id: \.offset) { item in
                    dayCard(item.element)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
        .safeAreaInset(edge: .bottom) { bottomBar }
        .appScreen()
        .navigationTitle(idea.group.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $askHealth, onDismiss: addIfAnswered) {
            IdeaHealthSheet()
        }
        .sheet(isPresented: $showReadyMade) {
            ReadyMadeView { routine in
                model.addRoutine(routine, show: true)
                showReadyMade = false
                open(routine.id)
            }
        }
    }

    // MARK: Notes

    @ViewBuilder private var healthNote: some View {
        switch gate {
        case .refer(let messages):
            note("Check With a Professional First", messages)
        case .light(let messages):
            note("Start Lighter", messages + ["These routines are fixed, so they can't be eased for you. Build a Routine for Me keeps the effort light."])
        case .askHealth, .open:
            EmptyView()
        }
    }

    @ViewBuilder private var fitNote: some View {
        if let profile = model.profile {
            let fit = IdeaLibrary.fit(idea, profile: profile, library: model.library)
            let lines = [
                fit.missingEquipment.isEmpty ? nil : "Uses equipment you haven't listed: \(list(fit.missingEquipment.map(\.label))).",
                fit.loadsSoreAreas.isEmpty ? nil : "Loads an area you asked to go easy on: \(list(fit.loadsSoreAreas)).",
                fit.aboveExperience.isEmpty ? nil : "Meant for more experience than you have listed: \(list(fit.aboveExperience)).",
            ].compactMap { $0 }
            if !lines.isEmpty { note("Before You Add It", lines + ["You can change any exercise after adding it."]) }
        }
    }

    private func note(_ title: String, _ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: "exclamationmark.triangle").font(.headline)
            ForEach(lines, id: \.self) { (line: String) in Text(line).font(.subheadline) }
        }
        .card()
    }

    private var reasons: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Why It’s Built This Way")
            ForEach(idea.why, id: \.self) { (reason: String) in Text(reason).font(.subheadline) }
        }
        .card()
    }

    // MARK: Workouts

    private func dayCard(_ day: RoutineDay) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(day.name).font(.plate(.headline)).accessibilityAddTraits(.isHeader)
                Text("About \(Coach.estimateMinutes(day.exercises)) minutes").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(day.exercises) { (re: RoutineExercise) in exerciseRow(re) }
        }
        .card()
    }

    private func exerciseRow(_ re: RoutineExercise) -> some View {
        let exercise = model.exercise(re.exerciseId)
        return HStack(spacing: 10) {
            if let exercise, !typeSize.isAccessibilitySize {
                MovementThumbnail(exerciseId: exercise.id)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(model.name(re.exerciseId)).font(.headline)
                Text(liftText(re, exercise, nil, model.unit)).font(.subheadline)
                Text(effort(re)).font(.subheadline).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private func effort(_ re: RoutineExercise) -> String {
        let pair = re.supersetGroup.map { "Pair \($0). " } ?? ""
        return "\(pair)Rest \(clockText(Double(re.restSec))), stop \(plural(re.rir, "rep")) short"
    }

    // MARK: Adding

    private var bottomBar: some View {
        Group {
            if let added {
                Button("Open Routine") { open(added.id) }.buttonStyle(.primary)
            } else {
                switch gate {
                case .askHealth: Button("Add Routine") { askHealth = true }.buttonStyle(.primary)
                case .open: Button("Add Routine", action: add).buttonStyle(.primary)
                case .refer, .light: Button("Build a Routine for Me") { showReadyMade = true }.buttonStyle(.primary)
                }
            }
        }
        .padding(16)
        .background(.bar)
    }

    private func addIfAnswered() {
        if gate == .open { add() }
    }

    private func add() {
        let routine = idea.routine()
        model.addRoutine(routine)
        addedId = routine.id
        open(routine.id)
    }

    private func open(_ routineId: String) {
        router.openRoutine = routineId
        router.tab = .routines
    }

    private func list(_ names: [String]) -> String { names.formatted(.list(type: .and)) }
}

/// The same health questions as the other ready-made routines, asked once a year.
private struct IdeaHealthSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var answers = ScreeningAnswers()
    @State private var answered: Set<Int> = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("A quick health check").font(.plate(.title2)).accessibilityAddTraits(.isHeader)
                    Text("Ready-made routines set the exercises and effort for you, so these answers come first. They stay on this device.")
                    ScreeningForm(answers: $answers, answered: $answered)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
            .safeAreaInset(edge: .bottom) {
                Button("Continue", action: save)
                    .buttonStyle(.primary)
                    .disabled(answered.count < ScreeningForm.questions.count)
                    .padding(16)
                    .background(.bar)
            }
            .navigationTitle("Health Check")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private func save() {
        let given = answers
        model.updateProfile { p in
            p.screening = given
            p.screeningAt = nowMs()
        }
        dismiss()
    }
}
