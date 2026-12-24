import PlatewiseKit
import SwiftUI

/// Off, from the lifter's age, or from a maximum they know.
struct SettingsHeartZones: View {
    private enum Choice: Hashable { case off, age, own }
    /// Where the steppers start. Kept when switching between the two.
    private static let firstAge = 40

    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            Picker("Maximum heart rate", selection: choice) {
                Text("Off").tag(Choice.off)
                Text("From my age").tag(Choice.age)
                Text("I know mine").tag(Choice.own)
            }
            if current == .age {
                NumberStepper(label: "Your age", value: age, step: 1, range: range(HeartMax.ages))
            } else if current == .own {
                NumberStepper(label: "Beats per minute", value: own, step: 1, range: range(HeartMax.limits))
            }
            if let max = model.profile?.maxHeartRate { zones(max) }
        } header: {
            Text("Heart rate zones")
        } footer: {
            Text(footer)
        }
    }

    private func zones(_ max: Int) -> some View {
        ForEach(HeartZone.allCases, id: \.self) { zone in
            LabeledContent(zone.label, value: zone.rangeText(max: max))
        }
    }

    private var footer: String {
        guard let max = model.profile?.maxHeartRate else {
            return "See which zone you are in during a workout, and how long you spent in each one. Needs an Apple Watch."
        }
        let source = current == .age ? "Your maximum of \(max) is 220 minus your age. " : ""
        return source + "Zones are an estimate and can be off by 10 beats or more. A workout that is already going on your Apple Watch keeps its zones."
    }

    private var current: Choice {
        guard let saved = model.profile?.heartMax else { return .off }
        return saved.own == nil ? .age : .own
    }
    private var choice: Binding<Choice> {
        Binding(get: { current }, set: { (new: Choice) in
            guard new != current else { return }
            let old = model.profile?.heartMax
            let years = old?.age ?? Self.firstAge
            model.updateProfile { p in
                switch new {
                case .off: p.heartMax = nil
                case .age: p.heartMax = HeartMax(age: years)
                case .own: p.heartMax = HeartMax(age: old?.age, own: old?.bpm ?? HeartMax.estimate(age: years))
                }
            }
        })
    }
    private var age: Binding<Double> {
        Binding(get: { Double(model.profile?.heartMax?.age ?? Self.firstAge) }, set: { (v: Double) in
            guard v.isFinite else { return }
            model.updateProfile { $0.heartMax = HeartMax(age: Int(v.rounded())) }
        })
    }
    private var own: Binding<Double> {
        Binding(get: { Double(model.profile?.heartMax?.own ?? HeartMax.estimate(age: Self.firstAge)) }, set: { (v: Double) in
            guard v.isFinite else { return }
            model.updateProfile { $0.heartMax = HeartMax(age: $0.heartMax?.age, own: Int(v.rounded())) }
        })
    }
    private func range(_ r: ClosedRange<Int>) -> ClosedRange<Double> { Double(r.lowerBound)...Double(r.upperBound) }
}
