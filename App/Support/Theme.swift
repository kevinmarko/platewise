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
