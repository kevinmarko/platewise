import SwiftUI
import PlatewiseKit

struct SettingsHealthWorkouts: View {
    @Environment(PhoneServices.self) private var services

    private var health: HealthWorkouts { services.healthWorkouts }

    var body: some View {
        Section {
            content
        } header: {
            Text("Workouts from Other Apps")
        } footer: {
            Text("History can show workouts from Apple Watch’s Workout app and other apps, marked as from Apple Health. Platewise only reads them. They are not added to your records, charts or backups.")
        }
        .task { await health.load() }
    }

    @ViewBuilder private var content: some View {
        switch health.state {
        case .unavailable:
            Text("Apple Health isn’t available on this device.")
        case .off:
            Button("Show Apple Health Workouts") {
                Task { await health.turnOn() }
            }
        case .on:
            LabeledContent("Showing in History", value: "On")
            if health.foundNothing {
                Text(HealthWorkouts.nothingFound)
                OpenSettingsButton()
            }
            Button("Stop Showing Them") { health.turnOff() }
        }
    }
}
