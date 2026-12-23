import SwiftUI
import PlatewiseKit

struct WorkoutView: View {
    var body: some View { Text("WorkoutView") }
}
/// Adds the slim "workout in progress" bar above the tab bar.
struct WorkoutBar: ViewModifier {
    func body(content: Content) -> some View { content }
}
