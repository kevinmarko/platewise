import SwiftUI
import UniformTypeIdentifiers
import PlatewiseKit

struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var step = 1
    /// Everything not asked here keeps a default and can be changed later.
    @State private var draft = OnboardingView.startingProfile()
    @State private var readyMade = false
    @State private var restoring = false
    @State private var problem: String?

    private static func startingProfile() -> Profile {
        var p = Profile()
        p.equipment = []
        return p
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                switch step {
                case 1: basics
                case 2: equipment
                default: start
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .id(step)
        .background(Theme.background)
        .safeAreaInset(edge: .bottom) { bottomBar }
        .fileImporter(isPresented: $restoring, allowedContentTypes: [UTType.json], onCompletion: restore)
        .sheet(isPresented: $readyMade) {
            ReadyMadeView(onUse: useReadyMade, draft: $draft, onOwn: makeOwn)
        }
        .alert("Not restored", isPresented: hasProblem) {
            Button("OK") { problem = nil }
        } message: {
            Text(problem ?? "")
        }
    }

    private var hasProblem: Binding<Bool> {
        Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.plate(.title)).accessibilityAddTraits(.isHeader)
    }

    /// "Step 2 of 3" over a bar that fills as you go.
    private var stepLabel: some View {
        let accent: Accent = draft.accent ?? .lime
        return VStack(alignment: .leading, spacing: 6) {
            Text("Step \(step) of 3").font(.subheadline).foregroundStyle(.secondary)
            HStack(spacing: 4) {
                ForEach(1...3, id: \.self) { (n: Int) in
                    Capsule().fill(n <= step ? Theme.mark(accent) : Theme.field).frame(height: 5)
                }
            }
            .accessibilityHidden(true)
        }
    }

    // MARK: Step 1

    private var basics: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 16) {
                Image(systemName: "dumbbell.fill")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(Theme.mark(.lime))
                    .frame(width: 128, height: 128)
                    .overlay { Circle().strokeBorder(Theme.mark(.lime), lineWidth: 8) }
                    .accessibilityHidden(true)
                heading("Welcome to Platewise")
                Text("Make your routines, log every set and see the bar loaded for you.")
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.top, 32)
            .padding(.bottom, 8)
            VStack(alignment: .leading, spacing: 16) {
                stepLabel
                Text("Everything stays on this device. There’s no account and no server.")
                Text("Units").font(.headline)
                Picker("Units", selection: unit) {
                    Text("Pounds (lb)").tag(WeightUnit.lb)
                    Text("Kilograms (kg)").tag(WeightUnit.kg)
                }
                .pickerStyle(.segmented)
                NumberStepper(label: "Bar weight (\(draft.unit.rawValue))", value: barWeight, step: draft.unit == .lb ? 5 : 2.5, range: 0...100)
                    .id(draft.unit)
            }
            .padding(16)
        }
    }

    private var unit: Binding<WeightUnit> {
        Binding(get: { draft.unit }, set: { (u: WeightUnit) in
            guard u != draft.unit else { return }
            draft.unit = u
            draft.barKg = toKg(defaultBar(u), u)
            draft.smallestPlateKg = toKg(u == .lb ? 2.5 : 1.25, u)
        })
    }

    private var barWeight: Binding<Double> {
        Binding(get: { fromKg(draft.barKg, draft.unit) }, set: { draft.barKg = toKg($0, draft.unit) })
    }

    // MARK: Step 2

    private var equipment: some View {
        VStack(alignment: .leading, spacing: 16) {
            stepLabel
            heading("What Can You Train With?")
            EquipmentPicker(equipment: $draft.equipment)
        }
        .padding(16)
    }

    // MARK: Step 3

    private var start: some View {
        VStack(alignment: .leading, spacing: 12) {
            stepLabel
            heading("How Do You Want to Start?")
            option("Make My Own Routine", "Pick your exercises, sets and reps.", icon: "square.and.pencil", color: .green, action: makeOwn)
            option("Start From a Ready-Made Routine", "Answer a few questions and get one built for you.", icon: "wand.and.stars", color: .blue) { readyMade = true }
            option("Just Log a Workout", "Skip the setup and record as you train.", icon: "figure.strengthtraining.traditional", color: .orange, action: justLog)
            Text("Not sure? Start anywhere. You can use all three later.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
            Text("Stop if something hurts. Talk to a doctor before training if you have a heart condition, chest pain or fainting.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
        }
        .padding(16)
    }

    private func option(_ title: String, _ detail: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if !typeSize.isAccessibilitySize {
                    Image(systemName: icon)
                        .font(.title3)
                        .foregroundStyle(Color.white)
                        .frame(width: 44, height: 44)
                        .background(color, in: RoundedRectangle(cornerRadius: 10))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(Color.primary)
                    Text(detail).font(.subheadline).foregroundStyle(Color.secondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if !typeSize.isAccessibilitySize {
                    Image(systemName: "chevron.forward").foregroundStyle(.secondary)
                }
            }
            .card()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint(detail)
    }

    // MARK: Bottom

    private var bottomBar: some View {
        // Two buttons side by side break their words at the accessibility sizes.
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            if step == 1 {
                Button("Restore a Backup") { restoring = true }.buttonStyle(.secondary)
            } else {
                Button("Back") { step -= 1 }.buttonStyle(.secondary)
            }
            if step < 3 {
                Button("Continue") { step += 1 }
                    .buttonStyle(.primary)
                    .disabled((step == 2 && draft.equipment.isEmpty) || !(draft.barKg > 0))
            }
        }
        .padding(16)
        .background(Theme.background)
    }

    // MARK: Finishing
    // Saving the profile swaps this screen for the tabs, so the router is set first.

    private func makeOwn() {
        let routine = model.createRoutine()
        router.tab = .routines
        router.openRoutine = routine.id
        var p = draft
        p.activeRoutineId = routine.id
        model.saveProfile(p)
    }

    private func useReadyMade(_ routine: Routine) {
        router.tab = .today
        model.addRoutine(routine)
        var p = draft
        p.activeRoutineId = routine.id
        model.saveProfile(p)
    }

    private func justLog() {
        router.tab = .today
        model.saveProfile(draft)
    }

    private func restore(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            router.tab = .today
            try model.importBackup(data)
        } catch let error as BackupProblem {
            problem = error.message
        } catch {
            problem = "That file couldn’t be restored."
        }
    }
}
