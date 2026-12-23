import PlatewiseKit
import SwiftUI
import WidgetKit

/// The plate colours from the app's Theme, which is not part of this target.
func widgetPlate(_ a: Accent) -> Color {
    switch a {
    case .red: Color(red: 0.77, green: 0.07, blue: 0.18)
    case .blue: Color(red: 0.08, green: 0.31, blue: 0.71)
    case .green: Color(red: 0.04, green: 0.47, blue: 0.26)
    case .yellow: Color(red: 0.96, green: 0.74, blue: 0.04)
    }
}

extension Font {
    static func widgetPlate(_ style: Font.TextStyle) -> Font { .system(style, design: .default).weight(.heavy).width(.expanded) }
}

/// Shown until the app has shared something.
struct OpenTile: View {
    @Environment(\.widgetFamily) private var family
    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "dumbbell.fill")
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Open Platewise")
        case .accessoryInline:
            Text("Open Platewise")
        default:
            VStack(spacing: 6) {
                Image(systemName: "dumbbell.fill").font(.title2).widgetAccentable()
                Text("Open Platewise").font(.headline).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// Every widget: system background, limited text size, and the static tile when there is nothing to read.
struct WidgetFrame<Content: View>: View {
    let entry: SnapshotEntry
    @ViewBuilder let content: (WidgetSnapshot) -> Content
    var body: some View {
        inner
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .containerBackground(for: .widget) { Color(.systemBackground) }
    }
    @ViewBuilder private var inner: some View {
        if let snapshot = entry.snapshot, snapshot.ready {
            content(snapshot)
        } else {
            OpenTile()
        }
    }
}
