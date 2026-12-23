import SwiftUI
import PlatewiseKit

/// Sheet to search and pick exercises. multi: pick several in order, then "Add 4 exercises".
struct ExercisePicker: View {
    var title = "Add exercises"
    var multi = true
    let onPick: ([Exercise]) -> Void
    var body: some View { Text(title) }
}
/// Exercise page: cues, bests, trend, swaps. Push it inside a NavigationStack.
struct ExerciseDetailView: View {
    let id: String
    var body: some View { Text(id) }
}
