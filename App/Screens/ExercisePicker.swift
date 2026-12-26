import SwiftUI
import PlatewiseKit

private enum PickerRoute: Hashable {
    case detail(String)
    case create(String)
    case setUp(String)
}

/// Sheet to search and pick exercises. multi: pick several in order, then "Add 4 exercises".
/// With `onSetUp` (adding to a routine), tapping a name opens its sets, reps and weight, and the circles tick several.
struct ExercisePicker: View {
    var title: String
    var multi: Bool
    let onPick: ([Exercise]) -> Void
    let onSetUp: ((RoutineExercise) -> Void)?

    init(title: String = "Add Exercises", multi: Bool = true, onSetUp: ((RoutineExercise) -> Void)? = nil, onPick: @escaping ([Exercise]) -> Void) {
        self.title = title
        self.multi = multi
        self.onSetUp = onSetUp
        self.onPick = onPick
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var path: [PickerRoute] = []
    @State private var chosen: [String] = []

    var body: some View {
        NavigationStack(path: $path) {
            ExerciseBrowser(selected: multi ? chosen : nil,
                            onTap: { tap($0) },
                            onInfo: { path.append(.detail($0.id)) },
                            onOpen: onSetUp == nil ? nil : { path.append(.setUp($0.id)) },
                            onCreate: { path.append(.create($0)) })
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .primaryAction) {
                        Button { path.append(.create("")) } label: { Image(systemName: "plus") }
                            .accessibilityLabel("Create Exercise")
                    }
                }
                // Setting one up has its own button, so the bar only shows once something is ticked.
                .safeAreaInset(edge: .bottom) { if multi && (onSetUp == nil || !chosen.isEmpty) { addBar } }
                .navigationDestination(for: PickerRoute.self) { route in destination(route) }
        }
        .sensoryFeedback(.selection, trigger: chosen)
    }

    private var addBar: some View {
        Button(chosen.isEmpty ? "Tap exercises to add them" : "Add \(plural(chosen.count, "exercise"))") { addAll() }
            .buttonStyle(.primary)
            .disabled(chosen.isEmpty)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Theme.background)
    }

    @ViewBuilder private func destination(_ route: PickerRoute) -> some View {
        switch route {
        case .detail(let id): ExerciseDetailView(id: id)
        case .create(let name): CustomExerciseForm(initialName: name) { created($0) }
        case .setUp(let id):
            if let exercise = model.exercise(id) {
                ExerciseSetupView(exercise: exercise, others: chosen.filter { $0 != id }.count,
                                  onHowTo: { path.append(.detail(id)) },
                                  onAdd: { add($0) })
            }
        }
    }

    private func tap(_ exercise: Exercise) {
        guard multi else {
            onPick([exercise])
            dismiss()
            return
        }
        if let i = chosen.firstIndex(of: exercise.id) { chosen.remove(at: i) } else { chosen.append(exercise.id) }
    }
    private func created(_ exercise: Exercise) {
        guard onSetUp == nil else {
            path = [.setUp(exercise.id)]
            return
        }
        path = []
        tap(exercise)
    }
    /// The one that was set up goes after any that were ticked.
    private func add(_ entry: RoutineExercise) {
        let ticked = chosen.filter { $0 != entry.exerciseId }.compactMap { model.exercise($0) }
        if !ticked.isEmpty { onPick(ticked) }
        onSetUp?(entry)
        dismiss()
    }
    private func addAll() {
        onPick(chosen.compactMap { model.exercise($0) })
        dismiss()
    }
}

// MARK: Browsing, shared with the library

/// Search, filters and results. With `selected`, rows toggle and show their place in the order.
/// Without `onTap`, rows open the exercise page.
struct ExerciseBrowser: View {
    let selected: [String]?
    let onTap: ((Exercise) -> Void)?
    let onInfo: ((Exercise) -> Void)?
    /// When set, a tap on the name opens the exercise and only the circle ticks it.
    let onOpen: ((Exercise) -> Void)?
    let onCreate: (String) -> Void

    init(muscle: Muscle? = nil, selected: [String]? = nil, onTap: ((Exercise) -> Void)? = nil, onInfo: ((Exercise) -> Void)? = nil, onOpen: ((Exercise) -> Void)? = nil, onCreate: @escaping (String) -> Void) {
        self.selected = selected
        self.onTap = onTap
        self.onInfo = onInfo
        self.onOpen = onOpen
        self.onCreate = onCreate
        _muscle = State(initialValue: muscle)
    }

    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var muscle: Muscle?
    @State private var cardioOnly = false
    @State private var ownedOnly = true

    /// Most trained first, so the usual chips need no scrolling.
    private static let muscles: [Muscle] = [.chest, .back, .lats, .shoulders, .quads, .hamstrings, .glutes, .biceps, .triceps, .core, .calves, .lowerBack, .traps, .forearms, .adductors]

    var body: some View {
        let results = model.findExercises(query, muscle: muscle, ownedOnly: ownedOnly, cardioOnly: cardioOnly)
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let recent = trimmed.isEmpty ? recentMatches(results) : []
        let recentIds = Set(recent.map(\.id))
        let rest = recent.isEmpty ? results : results.filter { !recentIds.contains($0.id) }
        let places = self.places
        List {
            Group {
                if onOpen != nil && query.isEmpty {
                    Text("Tap a name to set sets, reps and weight. Tick circles to add several at once.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if !recent.isEmpty {
                    Section("Recently Used") {
                        ForEach(recent) { row($0, place: places[$0.id]) }
                    }
                }
                if !rest.isEmpty {
                    Section(recent.isEmpty ? plural(results.count, "exercise") : "Other exercises") {
                        ForEach(rest) { row($0, place: places[$0.id]) }
                    }
                }
                Section {
                    if results.isEmpty { nothing(trimmed) }
                    Button { onCreate(trimmed) } label: {
                        Label("Create Exercise", systemImage: "plus").frame(minHeight: 44)
                    }
                }
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .listStyle(.plain)
        .scrollDismissesKeyboard(.immediately)
        .safeAreaInset(edge: .top, spacing: 0) { filters }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search exercises")
        .autocorrectionDisabled()
    }

    private var places: [String: Int] {
        var out: [String: Int] = [:]
        for (i, id) in (selected ?? []).enumerated() { out[id] = i + 1 }
        return out
    }

    private func recentMatches(_ results: [Exercise]) -> [Exercise] {
        let ids = Set(results.map(\.id))
        return model.recentExercises.filter { ids.contains($0.id) }
    }

    private var filters: some View {
        VStack(spacing: 4) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ExerciseChip(label: "Cardio", on: cardioOnly) { cardioOnly.toggle(); muscle = nil }
                    ForEach(Self.muscles, id: \.self) { m in
                        ExerciseChip(label: m.label, on: muscle == m) { muscle = muscle == m ? nil : m; cardioOnly = false }
                    }
                }
                .padding(.horizontal, 16)
            }
            Toggle("My equipment only", isOn: $ownedOnly)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
        }
        .padding(.vertical, 6)
        .background(Theme.background)
    }

    @ViewBuilder private func nothing(_ trimmed: String) -> some View {
        Text(trimmed.isEmpty ? "Nothing matches these filters." : "Nothing matches \u{201C}\(trimmed)\u{201D} with these filters.")
        // Matches hidden by a filter, so nobody creates an exercise they already have.
        if muscle != nil || cardioOnly || ownedOnly {
            if !model.findExercises(query, muscle: nil, ownedOnly: false).isEmpty {
                Button("Clear Filters") { muscle = nil; cardioOnly = false; ownedOnly = false }
            }
        }
    }

    @ViewBuilder private func row(_ exercise: Exercise, place: Int?) -> some View {
        if let onTap, let onOpen {
            HStack(spacing: 12) {
                Button { onTap(exercise) } label: {
                    ExercisePlaceMark(place: place).frame(width: 34, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Select \(exercise.name)")
                .accessibilityValue(place.map { "Number \($0)" } ?? "")
                .accessibilityAddTraits(place == nil ? [] : .isSelected)
                Button { onOpen(exercise) } label: {
                    HStack(spacing: 12) {
                        ExerciseFigure(exerciseId: exercise.id)
                        ExerciseNameLabel(exercise: exercise)
                        Image(systemName: "chevron.right").foregroundStyle(.secondary).accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Color.primary)
            }
        } else if let onTap {
            HStack(spacing: 8) {
                Button { onTap(exercise) } label: {
                    HStack(spacing: 12) {
                        if selected != nil { ExercisePlaceMark(place: place) }
                        ExerciseFigure(exerciseId: exercise.id)
                        ExerciseNameLabel(exercise: exercise)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(place == nil ? [] : .isSelected)
                .accessibilityValue(place.map { "Number \($0)" } ?? "")
                if let onInfo {
                    Button { onInfo(exercise) } label: {
                        Image(systemName: "info.circle").font(.title3).frame(width: 44, height: 44)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("About \(exercise.name)")
                }
            }
        } else {
            NavigationLink {
                ExerciseDetailView(id: exercise.id)
            } label: {
                HStack(spacing: 12) {
                    ExerciseFigure(exerciseId: exercise.id)
                    ExerciseNameLabel(exercise: exercise)
                }
            }
        }
    }
}

private struct ExerciseNameLabel: View {
    let exercise: Exercise
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(exercise.name).font(.headline)
            Text(exercise.musclesText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        // Inside a button, a second line would otherwise be centred.
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }
}

/// A list figure, left out at accessibility text sizes so the words get the width.
private struct ExerciseFigure: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let exerciseId: String
    var body: some View {
        if !typeSize.isAccessibilitySize {
            MovementThumbnail(exerciseId: exerciseId, width: 72)
        }
    }
}

/// The order number of a picked exercise, or an empty circle.
private struct ExercisePlaceMark: View {
    @Environment(\.plateAccent) private var accent
    let place: Int?
    var body: some View {
        ZStack {
            if let place {
                Circle().fill(Theme.plate(accent))
                Text("\(place)")
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.4)
                    .lineLimit(1)
                    .foregroundStyle(Theme.onAccent(accent))
                    .padding(2)
            } else {
                Circle().strokeBorder(Theme.steel, lineWidth: 1.5)
            }
        }
        .frame(width: 30, height: 30)
        .accessibilityHidden(true)
    }
}

private struct ExerciseChip: View {
    @Environment(\.plateAccent) private var accent
    let label: String
    let on: Bool
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            HStack(spacing: 4) {
                if on { Image(systemName: "checkmark") }
                Text(label)
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .foregroundStyle(on ? Theme.onAccent(accent) : Color.primary)
            .background(on ? Theme.plate(accent) : Theme.field, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
