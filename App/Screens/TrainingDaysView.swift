import SwiftUI
import PlatewiseKit

/// The row in Settings that leads to the training days.
struct TrainingDaysLink: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationLink {
            TrainingDaysView()
        } label: {
            LabeledContent("Training Days", value: TrainingDays.summary(model.profile?.trainingDays))
        }
    }
}

struct TrainingDaysView: View {
    var body: some View {
        Form {
            Group {
                TrainingDaysPicker()
                TrainingDaysReminder()
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .navigationTitle("Training Days")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// One switch for each weekday, starting on the first day of the week where you live.
private struct TrainingDaysPicker: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            ForEach(TrainingDays.week(), id: \.self) { (day: Int) in
                Toggle(TrainingDays.name(day), isOn: chosen(day))
            }
        } header: {
            Text("Days")
        } footer: {
            Text("Pick the days you mean to train. Today shows the next one.")
        }
    }

    private func chosen(_ day: Int) -> Binding<Bool> {
        Binding(get: { TrainingDays.clean(model.profile?.trainingDays).contains(day) },
                set: { (on: Bool) in model.setTrainingDay(day, on: on) })
    }
}

private struct TrainingDaysReminder: View {
    @Environment(AppModel.self) private var model
    @Environment(PhoneServices.self) private var services

    private var isOn: Bool { model.profile?.trainingReminders == true }
    private var refused: Bool { services.reminders.allowed == false }

    var body: some View {
        Section {
            Toggle("Remind me on these days", isOn: reminding)
            if isOn {
                DatePicker("Time", selection: time, displayedComponents: .hourAndMinute)
            }
            if refused {
                Text("Notifications are off for Platewise, so it can’t remind you. Allow them in the Settings app.")
                OpenSettingsButton()
            } else if isOn && services.reminders.allowed == nil {
                Button("Allow Notifications") {
                    Task { await services.reminders.turnOn() }
                }
            }
        } header: {
            Text("Reminder")
        } footer: {
            Text(footer)
        }
    }

    private var reminding: Binding<Bool> {
        Binding(get: { isOn || services.reminders.asking }, set: { (on: Bool) in
            if on {
                Task { await services.reminders.turnOn() }
            } else {
                services.reminders.turnOff()
            }
        })
    }

    private var time: Binding<Date> {
        Binding(get: { TrainingDays.date(minute: TrainingDays.minute(model.profile)) },
                set: { (date: Date) in model.setReminderTime(date) })
    }

    private var footer: String {
        if isOn && TrainingDays.clean(model.profile?.trainingDays).isEmpty { return "Pick at least one day to get reminders." }
        if services.reminders.allowed == true, let next = TrainingDays.nextReminder(model.profile, after: Date()) {
            return "Next reminder: \(next.formatted(.dateTime.weekday(.wide))) at \(next.formatted(date: .omitted, time: .shortened))."
        }
        return "Your iPhone sends a notification on each day you pick."
    }
}

/// One quiet line on Today.
struct TrainingDayLine: View {
    @Environment(AppModel.self) private var model
    /// Read so the line is worked out again on return to the app, which may be on a new day.
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        if scenePhase != .background, let line = model.nextTrainingDayLine() {
            Text(line).font(.subheadline).foregroundStyle(.secondary)
        }
    }
}
