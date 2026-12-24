import SwiftUI
import PlatewiseKit

/// One exercise as Today shows it, planned or already in the workout.
struct TodayItem: Identifiable {
    var id: String
    var exercise: Exercise?
    var line: String
    var prescription: Prescription?
    var sets: Int
    var reps: Int?
}

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @State private var chosenDay: String?
    @State private var picking = false
    @State private var problem: String?

    private var refer: Bool { model.screening?.status == .refer }
    private var day: RoutineDay? {
        guard let r = model.todayRoutine else { return nil }
        return r.days.first { $0.id == chosenDay } ?? RoutineLogic.nextDay(r, sessions: model.sessions)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    band
                    details
                        .padding(16)
                }
            }
            .navigationTitle("Today")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape").frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .sheet(isPresented: $picking) { dayPicker }
            .alert("Could not start", isPresented: hasProblem) {
                Button("OK") { problem = nil }
            } message: {
                Text(problem ?? "")
            }
        }
    }

    private var hasProblem: Binding<Bool> {
        Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })
    }

    // MARK: What is on today

    private var items: [TodayItem] {
        let unit = model.unit
        if let active = model.active {
            return active.exercises.map { (e: SessionExercise) -> TodayItem in
                let ex = model.exercise(e.exerciseId)
                let working = e.sets.filter { $0.type != .warmup }.count
                var line = plural(working, "set")
                if let t = e.target {
                    let re = RoutineExercise(exerciseId: e.exerciseId, sets: t.sets, repLo: t.repLo, repHi: t.repHi, rir: t.rir, restSec: t.restSec)
                    line = liftText(re, ex, e.prescription, unit)
                }
                return TodayItem(id: e.id, exercise: ex, line: line, prescription: e.prescription, sets: e.prescription?.reps.count ?? e.target?.sets ?? working, reps: e.prescription?.reps.first ?? e.target?.repLo)
            }
        }
        return (day?.exercises ?? []).map { (re: RoutineExercise) -> TodayItem in
            let ex = model.exercise(re.exerciseId)
            let rx = model.prescription(re)
            return TodayItem(id: re.id, exercise: ex, line: liftText(re, ex, rx, unit), prescription: rx, sets: rx?.reps.count ?? re.sets, reps: rx?.reps.first ?? re.repLo)
        }
    }

    private var title: String {
        if let active = model.active { return active.name }
        if let r = model.todayRoutine, let d = day { return r.title(of: d) }
        return "Ready when you are"
    }

    private var subtitle: String? {
        if model.active != nil { return "Workout in progress" }
        guard let r = model.todayRoutine, let d = day else { return nil }
        let picked = d.id == RoutineLogic.nextDay(r, sessions: model.sessions)?.id ? "" : ", picked by you"
        return "About \(Coach.estimateMinutes(d.exercises)) minutes\(picked)"
    }

    // MARK: Band

    private var band: some View {
        let list = items
        return Band {
            Text(title).font(.plate(.largeTitle)).accessibilityAddTraits(.isHeader)
            if let subtitle { Text(subtitle).font(.subheadline) }
            hero(list)
            startButton
            WarmUpButton(day: day)
        }
    }

    private func loadedLift(_ list: [TodayItem]) -> TodayItem? {
        guard let p = model.profile else { return nil }
        return list.first { item in
            guard let ex = item.exercise, item.prescription?.weightKg != nil else { return false }
            return Coach.barFor(ex, p) > 0
        }
    }

    @ViewBuilder private func hero(_ list: [TodayItem]) -> some View {
        let lift = loadedLift(list)
        if let item = lift ?? list.first {
            if lift != nil, let kg = item.prescription?.weightKg, let p = model.profile {
                BarbellView(weightKg: kg, barKg: p.barKg, unit: p.unit, smallestPlateKg: p.smallestPlateKg)
            } else {
                Text(bigNumbers(item)).font(.plate(.largeTitle)).monospacedDigit().accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(item.exercise?.name ?? "Removed exercise").font(.headline)
                Text(item.line).font(.subheadline)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func bigNumbers(_ item: TodayItem) -> String {
        if let kg = item.prescription?.weightKg, kg > 0 { return weightText(kg, model.unit) }
        if let reps = item.reps { return "\(item.sets) × \(reps)" }
        return plural(item.sets, "set")
    }

    @ViewBuilder private var startButton: some View {
        if model.active != nil {
            Button("Resume workout") { router.showWorkout = true }.buttonStyle(.primaryOnBand)
        } else if let r = model.todayRoutine, let d = day, !d.exercises.isEmpty {
            Button("Start workout") { start(r.id, d.id) }.buttonStyle(.primaryOnBand)
        } else {
            Button("Start an empty workout", action: startEmpty).buttonStyle(.primaryOnBand)
        }
    }

    // MARK: Below the band

    private var details: some View {
        VStack(alignment: .leading, spacing: 24) {
            if refer { referSection }
            if !refer && model.todayRoutine == nil { noRoutine }
            emptyDay
            TodayLighterWeek()
            exerciseList
            otherStarts
            TodayWeek()
            TrainingDayLine()
            nudges
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text).font(.plate(.headline)).accessibilityAddTraits(.isHeader)
    }

    private var referSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                sectionTitle("Check with a clinician first")
            } icon: {
                Image(systemName: "exclamationmark.triangle")
            }
            ForEach(model.screening?.messages ?? [], id: \.self) { (m: String) in Text(m) }
            Text("Your log and your own routines still work. Once a clinician has cleared you, update your answers in settings.")
            settingsRow("Update your health answers", detail: nil)
        }
    }

    private var noRoutine: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Make a routine")
            Text("A routine is a workout you save and repeat. Pick the exercises once, then start it with one tap.")
            Button(model.routines.isEmpty ? "Make a routine" : "Choose a routine", action: makeOrChoose)
                .buttonStyle(.secondary)
        }
    }

    @ViewBuilder private var emptyDay: some View {
        if model.active == nil, let r = model.todayRoutine, (day?.exercises.isEmpty ?? true) {
            VStack(alignment: .leading, spacing: 12) {
                Text(day == nil ? "This routine has no workouts yet." : "This workout has no exercises yet.")
                Button("Add exercises") { open(r.id) }.buttonStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var exerciseList: some View {
        let list = items
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                sectionTitle(model.active != nil ? "In this workout" : "Exercises").padding(.bottom, 8)
                ForEach(list) { (item: TodayItem) in
                    TodayExerciseRow(item: item)
                    Divider()
                }
            }
        }
    }

    @ViewBuilder private var otherStarts: some View {
        if model.active == nil {
            VStack(spacing: 8) {
                if let r = model.todayRoutine, r.days.count > 1 {
                    Button("Pick another workout") { picking = true }.buttonStyle(.secondary)
                }
                if let d = day, !d.exercises.isEmpty {
                    Button("Start an empty workout", action: startEmpty)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
        }
    }

    @ViewBuilder private var nudges: some View {
        if let p = model.profile {
            if model.sessions.count >= 5 && nowMs() - (p.lastBackupAt ?? 0) > 30 * dayMs {
                settingsRow("Back up your log", detail: p.lastBackupAt.map { "Last backup \($0.date.formatted(.dateTime.month(.abbreviated).day()))" } ?? "It lives only on this device")
            }
            if p.screeningAt > 0 && nowMs() - p.screeningAt > 365 * dayMs {
                settingsRow("Check your health answers again", detail: "It has been over a year")
            }
        }
    }

    private func settingsRow(_ title: String, detail: String?) -> some View {
        NavigationLink {
            SettingsView()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(Color.primary)
                    if let detail { Text(detail).font(.subheadline).foregroundStyle(Color.secondary) }
                }
                Spacer()
                Image(systemName: "chevron.forward").foregroundStyle(.secondary).accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var dayPicker: some View {
        NavigationStack {
            List(model.todayRoutine?.days ?? []) { (d: RoutineDay) in
                ChoiceRow(title: d.name, detail: d.exercises.map { model.name($0.exerciseId) }.joined(separator: ", "), isOn: d.id == day?.id) {
                    chosenDay = d.id
                    picking = false
                }
            }
            .listStyle(.plain)
            .navigationTitle("Pick a workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { picking = false } }
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: Actions

    private func start(_ routineId: String, _ dayId: String) {
        do {
            try model.startWorkout(routineId: routineId, dayId: dayId)
            chosenDay = nil
            router.showWorkout = true
        } catch WorkoutError.screeningRefer {
            problem = "Check with a clinician first. Then update your health answers in settings to use ready-made routines."
        } catch {
            problem = "Could not start the workout. Try again."
        }
    }

    private func startEmpty() {
        model.startEmpty()
        router.showWorkout = true
    }

    private func open(_ routineId: String) {
        router.openRoutine = routineId
        router.tab = .routines
    }

    private func makeOrChoose() {
        if model.routines.isEmpty {
            open(model.createRoutine().id)
        } else {
            router.tab = .routines
        }
    }
}
