import SwiftUI
import PlatewiseKit

/// Pushed from Today, so it brings no NavigationStack of its own.
struct SettingsView: View {
    var body: some View {
        Form {
            Group {
                SettingsWeights()
                SettingsTraining()
                SettingsWorkouts()
                SettingsHealthApp()
                SettingsHealthWorkouts()
                SettingsHeartZones()
                SettingsAlertsAndWatch()
                SettingsHealthAnswers()
                SettingsData()
                SettingsDelete()
                SettingsAbout()
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension AppModel {
    /// A two-way binding to one saved setting.
    func setting<T>(_ key: WritableKeyPath<Profile, T>, _ fallback: T) -> Binding<T> {
        Binding(get: { self.profile?[keyPath: key] ?? fallback },
                set: { new in self.updateProfile { $0[keyPath: key] = new } })
    }
}

private struct SettingsWeights: View {
    @Environment(AppModel.self) private var model

    private var unit: WeightUnit { model.unit }
    private var plates: [Double] {
        plateSizes(unit).filter { $0 <= (unit == .lb ? 10 : 5) }.reversed()
    }
    /// The matching choice, or 0 when the saved plate is none of them.
    private var plate: Double {
        let saved = fromKg(model.profile?.smallestPlateKg ?? 0, unit)
        return plates.first { abs($0 - saved) < 0.03 } ?? 0
    }
    private var plateChoice: Binding<Double> {
        Binding(get: { plate }, set: { (v: Double) in
            guard v > 0 else { return }
            let kg = toKg(v, unit)
            model.updateProfile { $0.smallestPlateKg = kg }
        })
    }
    private var bar: Binding<Double> {
        Binding(get: { fromKg(model.profile?.barKg ?? 0, unit) }, set: { (v: Double) in
            let kg = toKg(v, unit)
            model.updateProfile { $0.barKg = kg }
        })
    }

    var body: some View {
        Section("Weights") {
            Picker("Units", selection: model.setting(\.unit, .lb)) {
                Text("lb").tag(WeightUnit.lb)
                Text("kg").tag(WeightUnit.kg)
            }
            .pickerStyle(.segmented)
            NumberStepper(label: "Bar weight (\(unit.rawValue))", value: bar, step: unit == .lb ? 5 : 2.5, range: 0...200)
                .id(unit)
            Picker("Smallest plate you have", selection: plateChoice) {
                if plate == 0 {
                    Text(weightText(model.profile?.smallestPlateKg ?? 0, unit)).tag(0.0)
                }
                ForEach(plates, id: \.self) { (v: Double) in Text("\(numText(v)) \(unit.rawValue)").tag(v) }
            }
        }
    }
}

private struct SettingsTraining: View {
    @Environment(AppModel.self) private var model
    @AppStorage(Appearance.key) private var appearance: Appearance = .dark

    var body: some View {
        Section("Training") {
            Picker("Goal", selection: model.setting(\.goal, .general)) {
                Text("Strength").tag(Goal.strength)
                Text("Muscle").tag(Goal.muscle)
                Text("General").tag(Goal.general)
            }
            Picker("Workouts per Week", selection: model.setting(\.daysPerWeek, 3)) {
                ForEach([2, 3, 4, 5, 6], id: \.self) { (n: Int) in Text("\(n)").tag(n) }
            }
            TrainingDaysLink()
        }
        Section {
            EquipmentPicker(equipment: model.setting(\.equipment, []))
        } header: {
            Text("Equipment")
        } footer: {
            Text("The exercise picker shows what you can do with these.")
        }
        Section("Look") {
            Picker("Appearance", selection: $appearance) {
                Text("Dark").tag(Appearance.dark)
                Text("Light").tag(Appearance.light)
                Text("Match iPhone").tag(Appearance.system)
            }
            Picker("Highlight Color", selection: accent) {
                Text("Lime").tag(Accent.lime)
                Text("Red").tag(Accent.red)
                Text("Blue").tag(Accent.blue)
                Text("Green").tag(Accent.green)
                Text("Yellow").tag(Accent.yellow)
            }
        }
    }

    private var accent: Binding<Accent> {
        Binding(get: { model.profile?.accent ?? .lime }, set: { new in model.updateProfile { $0.accent = new } })
    }
}

private struct SettingsWorkouts: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section("During Workouts") {
            Toggle(isOn: model.setting(\.sound, true)) {
                VStack(alignment: .leading) {
                    Text("Sound")
                    Text("A tone when rest ends").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Toggle("Keep the screen awake", isOn: model.setting(\.keepAwake, true))
            NavigationLink {
                WeightSuggestionsView()
            } label: {
                LabeledContent("Weight Suggestions", value: model.profile?.suggestWeights == false ? "Off" : "On")
            }
            Toggle(isOn: model.setting(\.deloads, true)) {
                VStack(alignment: .leading) {
                    Text("Suggest lighter weeks")
                    Text("An easier week when your log shows you may need one").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct SettingsAbout: View {
    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var body: some View {
        Section("About") {
            Text("Platewise \(version)")
            Text("Your training data is stored on your iPhone and Apple Watch, with no account, server or tracking. It leaves only when you back up, export or share it yourself, or save workouts to Apple Health.")
            Text("Exercise names, tags and cues were written for this app.").foregroundStyle(.secondary)
            Text("Platewise is not medical advice. If something hurts or feels wrong, stop and see a professional.").foregroundStyle(.secondary)
        }
    }
}
