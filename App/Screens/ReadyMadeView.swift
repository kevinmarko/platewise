import SwiftUI
import PlatewiseKit

/// Sheet: style, days, health questions, preview. Hands back a routine; the caller saves it.
struct ReadyMadeView: View {
    let onUse: (Routine) -> Void
    var body: some View { Text("Ready-made") }
}
/// The health questions, shared with Settings.
struct ScreeningForm: View {
    @Binding var answers: ScreeningAnswers
    var body: some View { Text("") }
}
struct EquipmentPicker: View {
    @Binding var equipment: [Equipment]
    var body: some View { Text("") }
}
