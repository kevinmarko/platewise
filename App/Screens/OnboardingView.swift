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

    private var stepLabel: some View {
        Text("Step \(step) of 3").font(.subheadline).foregroundStyle(.secondary)
    }

    // MARK: Step 1

    private var basics: some View {
        VStack(alignment: .leading, spacing: 0) {
            Band {
                heading("Make your routines, log your sets")
                BarbellView(weightKg: toKg(225, .lb), barKg: toKg(45, .lb), unit: .lb, height: 96)
            }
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
            heading("What can you train with?")
            EquipmentPicker(equipment: $draft.equipment)
        }
        .padding(16)
    }

    // MARK: Step 3

    private var start: some View {
        VStack(alignment: .leading, spacing: 12) {
            stepLabel
            heading("How do you want to start?")
            Button("Make my own routine", action: makeOwn).buttonStyle(.primary)
            Button("Start from a ready-made routine") { readyMade = true }.buttonStyle(.secondary)
            Button("Just log a workout", action: justLog).buttonStyle(.secondary)
            Text("Stop if something hurts. Talk to a doctor before training if you have a heart condition, chest pain or fainting.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
        }
        .padding(16)
    }

    // MARK: Bottom

    private var bottomBar: some View {
        // Two buttons side by side break their words at the accessibility sizes.
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            if step == 1 {
                Button("Restore a backup") { restoring = true }.buttonStyle(.secondary)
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
        .background(.bar)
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
