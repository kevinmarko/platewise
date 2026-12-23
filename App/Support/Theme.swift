import SwiftUI
import PlatewiseKit

/// Colours come from competition plates.
enum Theme {
    static func plate(_ a: Accent) -> Color {
        switch a {
        case .red: Color(red: 0.77, green: 0.07, blue: 0.18)
        case .blue: Color(red: 0.08, green: 0.31, blue: 0.71)
        case .green: Color(red: 0.04, green: 0.47, blue: 0.26)
        case .yellow: Color(red: 0.96, green: 0.74, blue: 0.04)
        }
    }
    /// For text and icons. Lighter in dark mode, where the plate colours are too dim to read on black.
    static func ink(_ a: Accent, dark: Bool) -> Color {
        switch a {
        case .red: dark ? Color(red: 1, green: 0.42, blue: 0.48) : plate(a)
        case .blue: dark ? Color(red: 0.5, green: 0.69, blue: 1) : plate(a)
        case .green: dark ? Color(red: 0.36, green: 0.82, blue: 0.57) : plate(a)
        case .yellow: dark ? plate(a) : Color(red: 0.48, green: 0.35, blue: 0)
        }
    }
    static let plateWhite = Color(red: 0.95, green: 0.945, blue: 0.93)
    static let steel = Color(red: 0.55, green: 0.55, blue: 0.59)
    /// Text on the accent colour.
    static func onAccent(_ a: Accent) -> Color { a == .yellow ? .black : .white }
}

extension Font {
    /// Wide, heavy lettering for titles and numbers, like the figures cast into a plate. Scales with Dynamic Type.
    static func plate(_ style: Font.TextStyle) -> Font { .system(style, design: .default).weight(.heavy).width(.expanded) }
}

private struct AccentKey: EnvironmentKey { static let defaultValue: Accent = .red }
extension EnvironmentValues { var plateAccent: Accent { get { self[AccentKey.self] } set { self[AccentKey.self] = newValue } } }
