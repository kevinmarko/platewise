import SwiftUI
import PlatewiseKit

/// Every exercise, with the same search and filters as the picker. Push it inside a NavigationStack.
struct LibraryView: View {
    /// Opens with this muscle already filtered.
    var muscle: Muscle? = nil
    @State private var creating: NewExercise?

    private struct NewExercise: Identifiable {
        let id = UUID()
        let name: String
    }

    var body: some View {
        ExerciseBrowser(muscle: muscle, onCreate: { creating = NewExercise(name: $0) })
            .navigationTitle(muscle?.label ?? "Exercises")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { creating = NewExercise(name: "") } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Create Exercise")
                }
            }
            .sheet(item: $creating) { item in
                NavigationStack {
                    CustomExerciseForm(initialName: item.name) { _ in creating = nil }
                        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { creating = nil } } }
                }
            }
    }
}

/// The Explore tab: ways to get a routine, workout ideas, and the exercises by muscle, as colored cards.
struct ExploreView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @State private var showReadyMade = false
    @State private var showPaste = false

    private static let muscles: [Muscle] = [.chest, .back, .shoulders, .biceps, .triceps, .core, .quads, .hamstrings, .glutes, .calves]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(text: "For You")
                    Button { showReadyMade = true } label: {
                        ExploreCard(title: "Build a Routine for Me", detail: "Answer a few questions about your time, equipment and experience.", color: .purple)
                    }
                    .buttonStyle(.plain)
                    Button { showPaste = true } label: {
                        ExploreCard(title: "Type or Paste a Routine", detail: "Turn a list from your notes into a routine you can start.", color: .blue)
                    }
                    .buttonStyle(.plain)
                    SectionTitle(text: "Workout Ideas").padding(.top, 12)
                    ChipColumns(items: IdeaGroup.allCases) { (g: IdeaGroup) in ideaCard(g) }
                    SectionTitle(text: "Muscles").padding(.top, 12)
                    ChipColumns(items: Self.muscles) { (m: Muscle) in muscleCard(m) }
                    NavigationLink {
                        LibraryView()
                    } label: {
                        Text("All Exercises")
                    }
                    .buttonStyle(.secondary)
                    .padding(.top, 8)
                }
                .padding(16)
            }
            .appScreen()
            .navigationTitle("Explore")
        }
        .sheet(isPresented: $showReadyMade) {
            ReadyMadeView { routine in
                model.addRoutine(routine, show: true)
                showReadyMade = false
                open(routine.id)
            }
        }
        .sheet(isPresented: $showPaste) {
            PasteRoutineView { routine in
                model.addRoutine(routine)
                showPaste = false
                open(routine.id)
            }
        }
    }

    private func ideaCard(_ group: IdeaGroup) -> some View {
        NavigationLink {
            IdeaListView(group: group)
        } label: {
            ExploreCard(title: group.title, detail: nil, color: color(group))
        }
        .buttonStyle(.plain)
    }

    private func color(_ group: IdeaGroup) -> ExploreColor {
        switch group {
        case .start, .home: .purple
        case .muscle, .single: .blue
        case .strength: .orange
        case .short: .green
        }
    }

    private func muscleCard(_ m: Muscle) -> some View {
        NavigationLink {
            LibraryView(muscle: m)
        } label: {
            ExploreCard(title: m.label, detail: nil, color: color(m))
        }
        .buttonStyle(.plain)
    }

    /// One color for pushing muscles, one for pulling, one for legs, one for the middle.
    private func color(_ m: Muscle) -> ExploreColor {
        switch m {
        case .chest, .shoulders, .triceps: .orange
        case .back, .biceps: .blue
        case .core: .purple
        default: .green
        }
    }

    private func open(_ routineId: String) {
        router.openRoutine = routineId
        router.tab = .routines
    }
}

/// Dark enough at both ends of each gradient for white text.
private enum ExploreColor {
    case purple, blue, green, orange
    var gradient: LinearGradient {
        let pair: (Color, Color)
        switch self {
        case .purple: pair = (Color(red: 0.52, green: 0.30, blue: 0.85), Color(red: 0.33, green: 0.18, blue: 0.64))
        case .blue: pair = (Color(red: 0.13, green: 0.45, blue: 0.80), Color(red: 0.12, green: 0.28, blue: 0.60))
        case .green: pair = (Color(red: 0.14, green: 0.50, blue: 0.24), Color(red: 0.05, green: 0.34, blue: 0.24))
        case .orange: pair = (Color(red: 0.73, green: 0.34, blue: 0.04), Color(red: 0.60, green: 0.16, blue: 0.14))
        }
        return LinearGradient(colors: [pair.0, pair.1], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

private struct ExploreCard: View {
    let title: String
    let detail: String?
    let color: ExploreColor

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.plate(.title3))
            if let detail { Text(detail).font(.subheadline) }
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(Color.white)
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: detail == nil ? 84 : 112, alignment: .topLeading)
        .background(color.gradient, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
        .contentShape(Rectangle())
    }
}
