import PlatewiseKit
import SwiftUI

/// The iPhone's Theme, brightened for the Watch's black background.
enum WatchTheme {
    static func plate(_ a: Accent) -> Color {
        switch a {
        case .lime: Color(red: 0.643, green: 0.949, blue: 0.039)
        case .red: Color(red: 0.84, green: 0.13, blue: 0.23)
        case .blue: Color(red: 0.16, green: 0.42, blue: 0.88)
        case .green: Color(red: 0.07, green: 0.53, blue: 0.30)
        case .yellow: Color(red: 0.96, green: 0.74, blue: 0.04)
        }
    }
    static func onAccent(_ a: Accent) -> Color { a == .yellow || a == .lime ? .black : .white }
    static let field = Color(white: 0.16)
}
extension Font {
    static func plate(_ style: Font.TextStyle) -> Font { .system(style, design: .default).weight(.bold) }
}
private struct AccentKey: EnvironmentKey { static let defaultValue: Accent = .lime }
extension EnvironmentValues { var plateAccent: Accent { get { self[AccentKey.self] } set { self[AccentKey.self] = newValue } } }

struct WatchPrimaryStyle: ButtonStyle {
    @Environment(\.plateAccent) private var accent
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(WatchTheme.onAccent(accent))
            .background(WatchTheme.plate(accent), in: RoundedRectangle(cornerRadius: 12))
            .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
    }
}
struct WatchSecondaryStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(WatchTheme.field, in: RoundedRectangle(cornerRadius: 12))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
extension ButtonStyle where Self == WatchPrimaryStyle { static var primary: WatchPrimaryStyle { WatchPrimaryStyle() } }
extension ButtonStyle where Self == WatchSecondaryStyle { static var secondary: WatchSecondaryStyle { WatchSecondaryStyle() } }

/// Live heart rate; nothing until there is a reading.
struct HeartRate: View {
    @Environment(WatchServices.self) private var services
    @Environment(AppModel.self) private var model
    var body: some View {
        if let bpm = services.heartRate {
            HStack(spacing: 8) {
                Label { Text("\(bpm)").monospacedDigit() } icon: { Image(systemName: "heart.fill").foregroundStyle(.red) }
                HeartZoneNow(bpm: bpm)
            }
                .font(.caption)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(heartRateSpoken(bpm, max: model.profile?.maxHeartRate))
        }
    }
}

/// "135 lb × 8" or "30:00, 3.1 mi"
func setText(_ set: SetLog, _ ex: Exercise?, _ unit: WeightUnit) -> String {
    if ex?.isCardio == true { return Cardio.setText(seconds: set.reps, meters: set.distanceM, ex, unit) }
    let timed = ex?.measure == .seconds
    guard set.weightKg > 0 else { return plural(set.reps, timed ? "second" : "rep") }
    return "\(ex?.loading == .bodyweight ? "+" : "")\(weightText(set.weightKg, unit)) × \(set.reps)\(timed ? " s" : "")"
}
