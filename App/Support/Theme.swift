import SwiftUI
import PlatewiseKit

/// The look: charcoal screens, rounded cards, a lime highlight and blue action buttons.
/// The reasons behind each choice are in docs/DESIGN.md.
enum Theme {
    /// Screen, card and control backgrounds. Light and dark values live in the asset catalog.
    static let background = Color("AppBackground")
    static let card = Color("AppCard")
    static let field = Color("AppField")
    /// Filled action buttons. White text on it passes contrast in both modes.
    static let action = Color(red: 0.2, green: 0.4, blue: 0.75)
    /// The rest timer's ring and the minutes figure.
    static let ring = Color(red: 0.05, green: 0.52, blue: 0.86)
    static let lime = Color(red: 0.643, green: 0.949, blue: 0.039)
    static let cardRadius: CGFloat = 16
    /// The dark background and card, for a picture that leaves the app and must look the same everywhere.
    static let pictureBackground = Color(red: 0.086, green: 0.09, blue: 0.118)
    static let pictureCard = Color(red: 0.137, green: 0.141, blue: 0.18)

    /// For bars, lines and drawings, which sit on a card. Bright lime vanishes on white, so light mode deepens it.
    static func mark(_ a: Accent) -> Color { a == .lime ? Color("LimeInk") : plate(a) }

    static func plate(_ a: Accent) -> Color {
        switch a {
        case .lime: lime
        case .red: Color(red: 0.77, green: 0.07, blue: 0.18)
        case .blue: Color(red: 0.08, green: 0.31, blue: 0.71)
        case .green: Color(red: 0.04, green: 0.47, blue: 0.26)
        case .yellow: Color(red: 0.96, green: 0.74, blue: 0.04)
        }
    }
    /// For text and icons. Lighter in dark mode, where the plate colours are too dim to read on black.
    static func ink(_ a: Accent, dark: Bool) -> Color {
        switch a {
        case .lime: Color("LimeInk")
        case .red: dark ? Color(red: 1, green: 0.42, blue: 0.48) : plate(a)
        case .blue: dark ? Color(red: 0.5, green: 0.69, blue: 1) : plate(a)
        case .green: dark ? Color(red: 0.36, green: 0.82, blue: 0.57) : plate(a)
        case .yellow: dark ? plate(a) : Color(red: 0.48, green: 0.35, blue: 0)
        }
    }
    static let plateWhite = Color(red: 0.95, green: 0.945, blue: 0.93)
    static let steel = Color(red: 0.55, green: 0.55, blue: 0.59)
    /// Text on the accent colour.
    static func onAccent(_ a: Accent) -> Color { a == .yellow || a == .lime ? .black : .white }
}

extension Font {
    /// Bold system lettering for titles and numbers. Scales with Dynamic Type.
    static func plate(_ style: Font.TextStyle) -> Font { .system(style, design: .default).weight(.bold) }
}

private struct AccentKey: EnvironmentKey { static let defaultValue: Accent = .lime }
extension EnvironmentValues { var plateAccent: Accent { get { self[AccentKey.self] } set { self[AccentKey.self] = newValue } } }

/// Dark is the default look. Chosen in Settings.
enum Appearance: String, CaseIterable {
    case dark, light, system
    static let key = "appearance"
    var scheme: ColorScheme? {
        switch self {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }
}

extension View {
    /// The charcoal screen behind a List, Form or ScrollView.
    func appScreen() -> some View { scrollContentBackground(.hidden).background(Theme.background) }
    /// A rounded card for content outside a List.
    func card() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
    }
}
