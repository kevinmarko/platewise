import PlatewiseKit
import SwiftUI
import WidgetKit

/// The next workout, or the one in progress.
struct NextWorkoutSection: View {
    let snapshot: WidgetSnapshot
    /// How many exercise names fit.
    let rows: Int
    @Environment(\.colorScheme) private var scheme

    /// The plate colours are too dim as small text on black, and yellow too pale on white.
    private var captionColor: Color {
        scheme == .dark || snapshot.accent == .yellow ? Color.primary : widgetPlate(snapshot.accent)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let active = snapshot.active {
                inProgress(active)
            } else if let next = snapshot.next {
                upcoming(next)
            } else {
                nothing
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(captionColor)
            .widgetAccentable()
            .lineLimit(2)
    }
    private func title(_ text: String) -> some View {
        Text(text).font(.widgetPlate(.headline)).lineLimit(2).minimumScaleFactor(0.7)
    }

    @ViewBuilder private func inProgress(_ active: WidgetSnapshot.Active) -> some View {
        caption("Workout in progress")
        title(active.name)
        Text(active.startedAt.date, style: .timer).font(.widgetPlate(.title2)).monospacedDigit().lineLimit(1)
        Text("Tap to carry on").font(.caption).foregroundStyle(.secondary)
    }

    @ViewBuilder private func upcoming(_ next: WidgetSnapshot.Next) -> some View {
        caption("Next workout")
        title(next.title)
        ForEach(Array(next.exercises.prefix(rows).enumerated()), id: \.offset) { item in
            Text(item.element).font(.caption).lineLimit(1)
        }
        Spacer(minLength: 0)
        Text(footer(next)).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
    }
    private func footer(_ next: WidgetSnapshot.Next) -> String {
        let more = next.exercises.count - rows
        let time = "About \(next.minutes) min"
        return more > 0 ? "\(time), \(more) more" : time
    }

    @ViewBuilder private var nothing: some View {
        caption("Next workout")
        if snapshot.held {
            Text("Check with a clinician before using this ready-made routine.").font(.caption).minimumScaleFactor(0.8)
        } else {
            Text("Make or pick a routine in Platewise.").font(.subheadline)
        }
    }
}

/// Where a tap on the next workout goes: the workout itself, or Today with its start button.
func nextLink(_ snapshot: WidgetSnapshot?) -> URL {
    snapshot?.active == nil ? DeepLink.today.url : DeepLink.workout.url
}

struct NextWorkoutView: View {
    let entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family
    var body: some View {
        WidgetFrame(entry: entry) { snapshot in
            NextWorkoutSection(snapshot: snapshot, rows: family == .systemSmall ? 2 : 3)
        }
        .widgetURL(nextLink(entry.snapshot))
    }
}

struct NextWorkoutWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PlatewiseNext", provider: SnapshotProvider()) { entry in
            NextWorkoutView(entry: entry)
        }
        .configurationDisplayName("Next workout")
        .description("What is next in your routine.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
