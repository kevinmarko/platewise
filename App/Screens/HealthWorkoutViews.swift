import SwiftUI
import PlatewiseKit

/// Miles where the iPhone's region uses them for distance.
private var usesMiles: Bool { Locale.current.measurementSystem != .metric }

/// A History row for a workout another app recorded.
struct HealthWorkoutRow: View {
    let workout: ExternalWorkout

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(workout.title).font(.headline)
            Text(HistoryText.day(workout.start.ms)).font(.subheadline).foregroundStyle(.secondary)
            Text(workout.detail(miles: usesMiles)).font(.subheadline).foregroundStyle(.secondary)
            Label("From Apple Health, recorded by \(workout.source)", systemImage: "heart")
                .font(.subheadline.weight(.semibold))
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// Everything Platewise reads about one of them. Nothing can be changed here.
struct HealthWorkoutView: View {
    let workout: ExternalWorkout

    var body: some View {
        List {
            Section {
                LabeledContent("Date", value: workout.start.formatted(date: .abbreviated, time: .omitted))
                LabeledContent("Started", value: workout.start.formatted(date: .omitted, time: .shortened))
                LabeledContent("Duration", value: workout.durationText)
                if let distance = workout.distanceText(miles: usesMiles) { LabeledContent("Distance", value: distance) }
                if let energy = workout.energyText { LabeledContent("Active Energy", value: energy) }
                LabeledContent("Recorded By", value: workout.source)
            } footer: {
                Text("From Apple Health. Platewise only reads it, so change or delete it in the app that recorded it or in Health.")
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .navigationTitle(workout.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
