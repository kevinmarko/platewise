import SwiftUI
import PlatewiseKit

/// Every exercise, with the same search and filters as the picker. Push it inside a NavigationStack.
struct LibraryView: View {
    @State private var creating: NewExercise?

    private struct NewExercise: Identifiable {
        let id = UUID()
        let name: String
    }

    var body: some View {
        ExerciseBrowser(onCreate: { creating = NewExercise(name: $0) })
            .navigationTitle("Exercises")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { creating = NewExercise(name: "") } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Create exercise")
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
