import SwiftUI
import UIKit
import PlatewiseKit

private struct OpenSettingsButton: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button("Open the Settings app") {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        }
    }
}

struct SettingsHealthApp: View {
    @Environment(PhoneServices.self) private var services

    var body: some View {
        Section {
            content
        } header: {
            Text("Apple Health")
        } footer: {
            Text("Each finished workout is saved as strength training, with when it started and how long it took. If your Apple Watch took part, it saves the workout with your heart rate. Your sets and weights stay in Platewise.")
        }
    }

    @ViewBuilder private var content: some View {
        switch services.health {
        case .unavailable:
            Text("Apple Health isn’t available on this device.")
        case .off:
            Button("Save workouts to Apple Health") {
                Task { await services.turnOnHealth() }
            }
        case .on:
            LabeledContent("Saving workouts", value: "On")
            Button("Stop saving to Apple Health") { services.turnOffHealth() }
        case .denied:
            Text("Platewise isn’t allowed to save to Health. In the Settings app, open Privacy & Security, then Health, then Platewise, and allow workouts.")
            OpenSettingsButton()
        }
    }
}

struct SettingsAlertsAndWatch: View {
    @Environment(AppModel.self) private var model
    @Environment(PhoneServices.self) private var services

    var body: some View {
        Section {
            alerts
        } header: {
            Text("Rest alerts")
        } footer: {
            Text("A notification tells you when rest ends while your iPhone is locked or you are in another app.")
        }
        Section {
            watch
        } header: {
            Text("Apple Watch")
        } footer: {
            if services.watchInstalled { Text("A workout shows on both. Open Platewise on your watch to log there and see your heart rate, or let your iPhone open it.") }
        }
    }

    @ViewBuilder private var alerts: some View {
        if services.alertsAllowed == true {
            LabeledContent("Notifications", value: "Allowed")
        } else if services.alertsAllowed == false {
            Text("Notifications are off for Platewise.")
            OpenSettingsButton()
        } else {
            Button("Allow rest alerts") {
                Task { await services.askForAlerts() }
            }
        }
    }

    @ViewBuilder private var watch: some View {
        if !services.watchPaired {
            Text("No Apple Watch is paired with this iPhone.")
        } else if !services.watchInstalled {
            Text("Platewise isn’t on your watch yet. Install it from the Watch app on your iPhone.")
        } else {
            LabeledContent("Last sent", value: services.lastWatchSync?.formatted(date: .abbreviated, time: .shortened) ?? "Not yet")
            Toggle("Open on watch when I start a workout", isOn: Binding(get: { model.profile?.openWatchApp == true }, set: { on in model.updateProfile { $0.openWatchApp = on } }))
            Button("Send to Watch now") { services.syncWatchNow() }
        }
    }
}

struct SettingsHealthAnswers: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let p = model.profile, p.screeningAt > 0 {
            Section("Health check") {
                if nowMs() - p.screeningAt > 365 * dayMs {
                    Text("You last answered on \(p.screeningAt.date.formatted(date: .long, time: .omitted)). Check your answers again.")
                    Button("My answers are still right") { model.updateProfile { $0.screeningAt = nowMs() } }
                }
                ScreeningForm(answers: answers)
                ForEach(Coach.assessScreening(p.screening).messages, id: \.self) { (m: String) in
                    Text(m).font(.subheadline)
                }
                if !p.screening.symptoms && (Coach.assessScreening(p.screening).status == .refer || p.screening.clearedByClinician == true) {
                    Toggle("A clinician has cleared me to exercise", isOn: cleared)
                }
            }
        }
    }

    private var answers: Binding<ScreeningAnswers> {
        Binding(get: { model.profile?.screening ?? ScreeningAnswers() }, set: save)
    }

    private var cleared: Binding<Bool> {
        Binding(get: { model.profile?.screening.clearedByClinician == true }, set: { (on: Bool) in
            var a = model.profile?.screening ?? ScreeningAnswers()
            a.clearedByClinician = on
            save(a)
        })
    }

    private func save(_ a: ScreeningAnswers) {
        model.updateProfile { p in
            p.screening = a
            p.screeningAt = nowMs()
        }
    }
}
