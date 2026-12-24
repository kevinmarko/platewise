import SwiftUI
import PlatewiseKit

private enum RoutinesRoute: Hashable {
    case editor(String, adding: Bool)
    case library
}

struct RoutinesView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @State private var path: [RoutinesRoute] = []
    @State private var showReadyMade = false
    @State private var showPaste = false
    @State private var undo: RoutineUndo?
    @State private var problem: StartProblem?

    var body: some View {
        NavigationStack(path: $path) {
            // The container stays put while the empty state turns into the list, so a push made at that moment is not lost.
            ZStack { content }
                .navigationTitle("Routines")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button { create() } label: { Label("Empty routine", systemImage: "plus") }
                            Button { showPaste = true } label: { Label("Type or Paste a Routine", systemImage: "doc.on.clipboard") }
                        } label: { Image(systemName: "plus") }
                            .accessibilityLabel("New Routine")
                    }
                }
                .navigationDestination(for: RoutinesRoute.self) { route in destination(route) }
                .safeAreaInset(edge: .bottom) { RoutineUndoBar(undo: $undo) }
        }
        .sheet(isPresented: $showReadyMade) {
            ReadyMadeView { routine in use(routine) }
        }
        .sheet(isPresented: $showPaste) {
            PasteRoutineView { routine in
                model.addRoutine(routine)
                showPaste = false
                path = [.editor(routine.id, adding: false)]
            }
        }
        .startProblemAlert($problem)
        .onAppear { openRequested() }
        .onChange(of: router.openRoutine) { _, _ in openRequested() }
    }

    @ViewBuilder private var content: some View {
        if model.routines.isEmpty { emptyState } else { list }
    }

    @ViewBuilder private func destination(_ route: RoutinesRoute) -> some View {
        switch route {
        case .editor(let id, let adding): RoutineEditor(id: id, startsAdding: adding).id(id)
        case .library: LibraryView()
        }
    }

    private var emptyState: some View {
        ScrollView {
            VStack(spacing: 16) {
                BarbellView(weightKg: toKg(135, .lb), barKg: toKg(45, .lb), unit: .lb)
                    .accessibilityHidden(true)
                Text("No Routines Yet").font(.plate(.title2))
                Text("Pick your exercises, then start them from here or from Today.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("New Routine") { create() }.buttonStyle(.primary)
                Button("Type or Paste a Routine") { showPaste = true }.buttonStyle(.secondary)
                Button("Start From a Ready-Made Routine") { showReadyMade = true }.buttonStyle(.secondary)
                Button("Exercise Library") { path.append(.library) }.frame(minHeight: 44)
            }
            .padding(24)
        }
    }

    private var ordered: [Routine] {
        let active = model.profile?.activeRoutineId
        return model.routines.filter { $0.id == active } + model.routines.filter { $0.id != active }
    }

    private var list: some View {
        List {
            Group {
                ForEach(ordered) { routine in
                    Section {
                        ForEach(routine.days) { day in
                            RoutineWorkoutRow(routine: routine, day: day,
                                              open: { path.append(.editor(routine.id, adding: false)) },
                                              start: { start(routine.id, day.id) })
                                .contextMenu { actions(routine) }
                        }
                    } header: {
                        header(routine)
                    }
                }
                Section {
                    Button { showReadyMade = true } label: {
                        Label("Start From a Ready-Made Routine", systemImage: "square.stack").frame(minHeight: 44)
                    }
                    NavigationLink(value: RoutinesRoute.library) {
                        Label("Exercise Library", systemImage: "magnifyingglass").frame(minHeight: 44)
                    }
                }
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .listStyle(.insetGrouped)
    }

    private func header(_ routine: Routine) -> some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(routine.name)
                    .font(.plate(.title3))
                    .foregroundStyle(Color.primary) // .primary alone turns grey in a section header
                    .accessibilityAddTraits(.isHeader)
                if routine.id == model.profile?.activeRoutineId {
                    Label("On Today", systemImage: "checkmark")
                        .labelStyle(TightLabel())
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.secondary)
                }
            }
            Spacer(minLength: 8)
            Menu { actions(routine) } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Options for \(routine.name)")
        }
        .textCase(nil)
    }

    @ViewBuilder private func actions(_ routine: Routine) -> some View {
        Button { path.append(.editor(routine.id, adding: false)) } label: { Label("Edit", systemImage: "pencil") }
        if routine.id != model.profile?.activeRoutineId {
            Button { model.updateProfile { $0.activeRoutineId = routine.id } } label: { Label("Show on Today", systemImage: "dumbbell") }
        }
        ShareLink(item: RoutineText.share(routine, library: model.library)) { Label("Share", systemImage: "square.and.arrow.up") }
        Button { _ = model.duplicateRoutine(routine.id) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
        Button(role: .destructive) { delete(routine) } label: { Label("Delete", systemImage: "trash") }
    }

    private func create() {
        let routine = model.createRoutine()
        path = [.editor(routine.id, adding: true)]
    }
    private func use(_ routine: Routine) {
        model.addRoutine(routine, show: true)
        showReadyMade = false
        path = [.editor(routine.id, adding: true)]
    }
    private func delete(_ routine: Routine) {
        let wasOnToday = routine.id == model.profile?.activeRoutineId
        guard let gone = model.deleteRoutine(routine.id) else { return }
        undo = RoutineUndo(message: "\(gone.name) deleted") { model.addRoutine(gone, show: wasOnToday) }
    }
    private func start(_ routineId: String, _ dayId: String) {
        problem = beginWorkout(model, router, routineId: routineId, dayId: dayId)
    }
    private func openRequested() {
        guard let id = router.openRoutine else { return }
        path = [.editor(id, adding: false)]
        router.openRoutine = nil
    }
}

private struct RoutineWorkoutRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    let routine: Routine
    let day: RoutineDay
    let open: () -> Void
    let start: () -> Void

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        layout {
            Button(action: open) {
                HStack(spacing: 12) {
                    if let first = day.exercises.first, !typeSize.isAccessibilitySize {
                        MovementThumbnail(exerciseId: first.exerciseId)
                    }
                    summary
                }
            }
                .buttonStyle(.plain)
                .accessibilityHint("Edits the routine")
            if !day.exercises.isEmpty {
                Button("Start", action: start)
                    .buttonStyle(RoutineStartStyle())
                    .accessibilityLabel("Start \(routine.title(of: day))")
            }
        }
        .padding(.vertical, 4)
    }

    private var size: String {
        day.exercises.isEmpty ? "No exercises yet" : "\(plural(day.exercises.count, "exercise")), about \(Coach.estimateMinutes(day.exercises)) min"
    }
    private var summary: some View {
        VStack(alignment: .leading, spacing: 3) {
            if routine.days.count > 1 {
                Text(day.name).font(.headline)
                Text(size).font(.subheadline)
            } else {
                Text(size).font(.headline)
            }
            if !day.exercises.isEmpty {
                Text(day.exercises.map { model.name($0.exerciseId) }.joined(separator: ", "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(typeSize.isAccessibilitySize ? 4 : 2)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
    }
}

// MARK: Shared by the routine screens

/// Small filled Start button.
struct RoutineStartStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .foregroundStyle(Color.white)
            .background(Theme.action, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct RoutineUndo: Identifiable {
    let id = UUID()
    let message: String
    let restore: () -> Void
}

/// "Removed. Undo" bar. Goes away by itself, except with VoiceOver on.
struct RoutineUndoBar: View {
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Binding var undo: RoutineUndo?

    init(undo: Binding<RoutineUndo?>) { _undo = undo }

    var body: some View {
        if let current = undo {
            HStack(spacing: 12) {
                Text(current.message).frame(maxWidth: .infinity, alignment: .leading)
                Button("Undo") { current.restore(); undo = nil }
                    .font(.headline)
                    .frame(minHeight: 44)
                Button { undo = nil } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
                    .accessibilityLabel("Dismiss")
            }
            .padding(.leading, 16)
            .padding(.trailing, 4)
            .padding(.vertical, 4)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .task(id: current.id) {
                guard !voiceOver else { return }
                try? await Task.sleep(for: .seconds(6))
                if !Task.isCancelled && undo?.id == current.id { undo = nil }
            }
        }
    }
}

enum StartProblem: Identifiable {
    case busy, refer, failed
    var id: Self { self }
    var title: String {
        switch self {
        case .busy: "A workout is already in progress"
        case .refer: "Check with a clinician first"
        case .failed: "The workout did not start"
        }
    }
    var message: String {
        switch self {
        case .busy: "Finish or discard it before you start another one."
        case .refer: "Your health answers say to see a clinician before this routine. Once you have, update your answers in Settings."
        case .failed: "Try again."
        }
    }
}

/// Starts a workout and shows it, or says why it can't.
@MainActor func beginWorkout(_ model: AppModel, _ router: Router, routineId: String, dayId: String) -> StartProblem? {
    if model.active != nil { return .busy }
    do {
        try model.startWorkout(routineId: routineId, dayId: dayId)
        router.showWorkout = true
        return nil
    } catch WorkoutError.screeningRefer {
        return .refer
    } catch {
        return .failed
    }
}

private struct StartProblemAlert: ViewModifier {
    @Environment(Router.self) private var router
    @Binding var problem: StartProblem?

    func body(content: Content) -> some View {
        content.alert(problem?.title ?? "", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } }), presenting: problem) { shown in
            if shown == .busy {
                Button("Open Workout") { router.showWorkout = true }
                Button("Cancel", role: .cancel) {}
            } else {
                Button("OK", role: .cancel) {}
            }
        } message: { shown in
            Text(shown.message)
        }
    }
}
extension View {
    func startProblemAlert(_ problem: Binding<StartProblem?>) -> some View { modifier(StartProblemAlert(problem: problem)) }
}

/// Icon and text close together; the list's own style leaves a wide gap.
private struct TightLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View { HStack(spacing: 4) { configuration.icon; configuration.title } }
}
