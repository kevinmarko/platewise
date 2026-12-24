import SwiftUI
import PlatewiseKit

/// Sheet: style, days, health questions, preview. Hands back a routine; the caller saves it.
/// It closes itself before calling `onUse`.
struct ReadyMadeView: View {
    let onUse: (Routine) -> Void
    /// The unsaved profile during setup. Leave nil once a profile exists.
    var draft: Binding<Profile>?
    /// "Make my own routine" when no routine can be offered. Without it the sheet only closes.
    var onOwn: (() -> Void)?

    init(onUse: @escaping (Routine) -> Void, draft: Binding<Profile>? = nil, onOwn: (() -> Void)? = nil) {
        self.onUse = onUse
        self.draft = draft
        self.onOwn = onOwn
    }

    private enum Step: Int { case style, time, experience, areas, health, result }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var loaded = false
    @State private var profile = Profile()
    /// Decided once, so saving the answers never removes the step you are on.
    @State private var askHealth = true
    @State private var answers = ScreeningAnswers()
    @State private var answered: Set<Int> = []
    @State private var step: Step = .style
    @State private var built: Routine?
    @State private var failed = false

    private var steps: [Step] {
        askHealth ? [.style, .time, .experience, .areas, .health, .result] : [.style, .time, .experience, .areas, .result]
    }
    private var index: Int { steps.firstIndex(of: step) ?? 0 }
    private var screening: ScreeningResult { Coach.assessScreening(answers) }
    private var refer: Bool { screening.status == .refer }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Step \(index + 1) of \(steps.count)").font(.subheadline).foregroundStyle(.secondary)
                    stepContent
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
            .id(step)
            .safeAreaInset(edge: .bottom) { bottomBar }
            .navigationTitle("Ready-made routine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .onAppear(perform: load)
    }

    @ViewBuilder private var stepContent: some View {
        switch step {
        case .style: styleStep
        case .time: timeStep
        case .experience: experienceStep
        case .areas: areasStep
        case .health: healthStep
        case .result: resultStep
        }
    }

    private func title(_ text: String) -> some View {
        Text(text).font(.plate(.title2)).accessibilityAddTraits(.isHeader)
    }

    private var styleStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            title("What kind of training?")
            ForEach(Coach.styles) { (s: TrainingStyle) in
                ChoiceRow(title: s.name, detail: "\(s.bestFor). \(s.approach)", isOn: profile.coachId == s.id) { profile.coachId = s.id }
            }
        }
    }

    private var timeStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            title("How much time do you have?")
            Text("Days per week").font(.headline)
            Picker("Days per week", selection: $profile.daysPerWeek) {
                ForEach([2, 3, 4, 5, 6], id: \.self) { (n: Int) in Text("\(n)").tag(n) }
            }
            .pickerStyle(.segmented)
            Text("Minutes per workout").font(.headline)
            Picker("Minutes per workout", selection: $profile.sessionMinutes) {
                ForEach([30, 45, 60, 75, 90], id: \.self) { (n: Int) in Text("\(n)").tag(n) }
            }
            .pickerStyle(.segmented)
        }
    }

    private static let levels: [(Experience, String, String)] = [
        (.new, "New or coming back", "You haven’t lifted before, or it’s been a long while."),
        (.novice, "Finding your feet", "A few months in. You know some lifts and still add weight often."),
        (.intermediate, "Experienced", "A year or more of steady training."),
        (.advanced, "Very experienced", "Several years of structured training."),
    ]

    private var experienceStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            title("How much have you lifted?")
            ForEach(Self.levels, id: \.0) { (level: (Experience, String, String)) in
                ChoiceRow(title: level.1, detail: level.2, isOn: profile.experience == level.0) { profile.experience = level.0 }
            }
        }
    }

    private var areasStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            title("Anywhere to go easy on?")
            Text("Exercises that load these areas heavily are left out. If something hurts, see a doctor or physical therapist.")
            ChipColumns(items: Limitation.allCases) { (area: Limitation) in
                ChoiceChip(title: area.label, isOn: profile.limitations.contains(area)) { flip(area) }
            }
        }
    }

    private var healthStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            title("A quick health check")
            Text("Ready-made routines set the exercises and effort for you, so these answers come first. They stay on this device.")
            ScreeningForm(answers: $answers, answered: $answered)
        }
    }

    @ViewBuilder private var resultStep: some View {
        if refer { referContent } else { preview }
    }

    private var referContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            title("Check with a professional first")
            ForEach(screening.messages, id: \.self) { (m: String) in Text(reword(m)) }
            Text("You can still make your own routine and log your workouts.")
            if let onOwn {
                Button("Make my own routine") { dismiss(); onOwn() }.buttonStyle(.secondary)
            }
            Button("Answer the health questions again") {
                askHealth = true
                answered = []
                answers = ScreeningAnswers()
                step = .health
            }
            .frame(minHeight: 44)
        }
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 16) {
            title("Your routine")
            if screening.status == .caution { caution }
            if failed {
                Text("We couldn’t make a routine from these answers. Go back and change them, or make your own.")
                if let onOwn {
                    Button("Make my own routine") { dismiss(); onOwn() }.buttonStyle(.secondary)
                }
            }
            if let routine = built { routinePreview(routine) }
        }
    }

    private var caution: some View {
        Label {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(screening.messages, id: \.self) { (m: String) in Text(reword(m)) }
            }
        } icon: {
            Image(systemName: "exclamationmark.triangle")
        }
    }

    private func routinePreview(_ routine: Routine) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(routine.name).font(.headline)
            ForEach(routine.rationale ?? [], id: \.self) { (reason: String) in
                Text(reword(reason)).font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(routine.days) { (day: RoutineDay) in dayPreview(day) }
        }
    }

    private func dayPreview(_ day: RoutineDay) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
            Text(day.name).font(.plate(.headline)).accessibilityAddTraits(.isHeader)
            if Coach.estimateMinutes(day.exercises) > 0 {
                Text("About \(Coach.estimateMinutes(day.exercises)) minutes").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(day.exercises) { (re: RoutineExercise) in
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.name(re.exerciseId))
                    Text(range(re)).font(.subheadline).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var bottomBar: some View {
        // Two buttons side by side break their words at the accessibility sizes.
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            if index > 0 {
                Button("Back") { step = steps[index - 1] }.buttonStyle(.secondary).frame(maxWidth: stacked ? .infinity : 110)
            }
            primaryButton
        }
        .padding(16)
        .background(.bar)
    }

    @ViewBuilder private var primaryButton: some View {
        if step != .result {
            Button(step == .areas && profile.limitations.isEmpty ? "Skip" : "Continue", action: forward)
                .buttonStyle(.primary)
                .disabled(step == .health && answered.count < ScreeningForm.questions.count)
        } else if refer {
            if !answers.symptoms {
                Button("A clinician has cleared me", action: clear).buttonStyle(.primary)
            }
        } else if !failed {
            Button("Use this routine", action: use).buttonStyle(.primary).disabled(built == nil)
        }
    }

    // MARK: Actions

    private func load() {
        guard !loaded else { return }
        loaded = true
        profile = draft?.wrappedValue ?? model.profile ?? Profile()
        askHealth = profile.screeningAt == 0 || nowMs() - profile.screeningAt > 365 * dayMs
        answers = askHealth ? ScreeningAnswers() : profile.screening
    }

    /// Writes to the saved profile, or to the draft during setup.
    private func store(_ change: (inout Profile) -> Void) {
        change(&profile)
        if model.profile != nil {
            model.updateProfile(change)
        } else if let draft {
            var p = draft.wrappedValue
            change(&p)
            draft.wrappedValue = p
        }
    }

    private func storeHealth() {
        let given = answers
        let now = nowMs()
        store { p in
            p.screening = given
            p.screeningAt = now
        }
    }

    private func forward() {
        let next = steps[min(index + 1, steps.count - 1)]
        if next == .result {
            // Health answers are worth keeping even if no routine comes of them.
            if askHealth && answered.count == ScreeningForm.questions.count { storeHealth() }
            build()
        }
        step = next
    }

    private func clear() {
        answers.clearedByClinician = true
        storeHealth()
        build()
    }

    private func build() {
        built = nil
        failed = false
        guard !refer else { return }
        var p = profile
        p.screening = answers
        if askHealth { p.screeningAt = nowMs() }
        if let style = Coach.styles.first(where: { $0.id == p.coachId }) { p.goal = style.goal }
        do { built = try Coach.buildPlan(profile: p, library: model.library, now: nowMs()) } catch { failed = true }
    }

    private func use() {
        guard let routine = built else { return }
        let chosen = profile
        let goal = Coach.styles.first(where: { $0.id == chosen.coachId })?.goal ?? chosen.goal
        store { p in
            p.coachId = chosen.coachId
            p.daysPerWeek = chosen.daysPerWeek
            p.sessionMinutes = chosen.sessionMinutes
            p.experience = chosen.experience
            p.limitations = chosen.limitations
            p.goal = goal
        }
        dismiss()
        onUse(routine)
    }

    private func flip(_ area: Limitation) {
        if let i = profile.limitations.firstIndex(of: area) { profile.limitations.remove(at: i) } else { profile.limitations.append(area) }
    }

    private func range(_ re: RoutineExercise) -> String {
        let reps = re.repLo == re.repHi ? "\(re.repLo)" : "\(re.repLo) to \(re.repHi)"
        let unit = model.exercise(re.exerciseId)?.measure == .seconds ? "seconds" : "reps"
        return "\(plural(re.sets, "set")) of \(reps) \(unit)"
    }

    /// The rules' wording predates "routines"; keep the screen consistent.
    private func reword(_ text: String) -> String {
        text.replacingOccurrences(of: "\\bplan(s?)\\b", with: "routine$1", options: .regularExpression)
            .replacingOccurrences(of: "\\bcoach\\b", with: "instructor", options: .regularExpression)
    }
}
