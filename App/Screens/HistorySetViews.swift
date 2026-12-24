import SwiftUI
import PlatewiseKit

struct HistoryRemovedSet {
    let entryId: String
    let set: SetLog
    let index: Int
}

struct HistoryReviewRow: View {
    let note: ReviewNote
    let unit: WeightUnit

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(heading).font(.headline)
                Text(HistoryText.inUnit(note.text, unit))
            }
        } icon: {
            Image(systemName: icon)
        }
        .accessibilityElement(children: .combine)
    }
    private var heading: String {
        switch note.kind {
        case .win: "Win"
        case .next: "Next time"
        case .watch: "Watch"
        case .refer: "Get it checked"
        }
    }
    private var icon: String {
        switch note.kind {
        case .win: "checkmark.circle"
        case .next: "arrow.right.circle"
        case .watch: "eye"
        case .refer: "exclamationmark.triangle"
        }
    }
}

/// What was planned for an exercise and why.
struct HistoryPlanText: View {
    let entry: SessionExercise
    let info: Exercise?
    let unit: WeightUnit

    var body: some View {
        if planned != nil || reason != nil {
            VStack(alignment: .leading, spacing: 2) {
                if let planned { Text(planned).foregroundStyle(.secondary) }
                if let reason { Text(reason) }
                if let from = info, entry.substitutedFrom != nil {
                    Text("\(from.name) replaced another exercise.").foregroundStyle(.secondary)
                }
            }
            .font(.subheadline)
        }
    }
    private var planned: String? {
        guard let t = entry.target else { return nil }
        if info?.isCardio == true { return "Planned: \(plural(t.sets, "set")) of \(Cardio.targetText(t.repLo, t.repHi))" }
        let range = t.repLo == t.repHi ? "\(t.repLo)" : "\(t.repLo) to \(t.repHi)"
        let what = info?.measure == .seconds ? "seconds" : "reps"
        return "Planned: \(plural(t.sets, "set")) of \(range) \(what), \(plural(t.rir, "rep")) in reserve"
    }
    private var reason: String? {
        entry.prescription.map { HistoryText.inUnit($0.reason, unit) }
    }
}

struct HistorySetRow: View {
    let set: SetLog
    let label: String
    let target: String?
    let info: Exercise?
    let unit: WeightUnit

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) { name; value; Spacer(); side }
                VStack(alignment: .leading, spacing: 2) { name; value; side }
            }
            if set.type == .drop || set.type == .failure {
                Text(HistoryText.typeName(set.type)).font(.footnote).foregroundStyle(.secondary)
            }
            if let target {
                Text("Target \(target)").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
    private var name: some View {
        Text(label).font(.subheadline).foregroundStyle(.secondary).frame(minWidth: 80, alignment: .leading)
    }
    private var value: some View {
        Text(HistoryText.set(set.weightKg, set.reps, unit, info, distance: set.distanceM))
            .monospacedDigit()
            .foregroundStyle(set.done ? Color.primary : Color.secondary)
    }
    @ViewBuilder private var side: some View {
        if !set.done {
            Text("Not done").font(.footnote).foregroundStyle(.secondary)
        } else if let rir = set.rir {
            Text("\(rir) in reserve").font(.footnote).foregroundStyle(.secondary)
        }
        if set.pain == true {
            Label("Pain", systemImage: "exclamationmark.triangle").font(.footnote.weight(.semibold))
        }
    }
    private var spoken: String {
        var parts = [label]
        if set.type == .drop || set.type == .failure { parts.append(HistoryText.typeName(set.type)) }
        parts.append(info?.isCardio == true ? Cardio.spoken(seconds: set.reps, meters: set.distanceM, info, unit) : HistoryText.set(set.weightKg, set.reps, unit, info))
        if let rir = set.rir { parts.append("\(plural(rir, "rep")) in reserve") }
        if !set.done { parts.append("not done") }
        if set.pain == true { parts.append("pain flagged") }
        if let target { parts.append("target was \(target)") }
        return parts.joined(separator: ", ")
    }
}

struct HistorySetEditor: View {
    let set: SetLog
    let label: String
    let info: Exercise?
    let unit: WeightUnit
    let change: ((inout SetLog) -> Void) -> Void
    let remove: () -> Void

    private var seconds: Bool { info?.measure == .seconds }
    private var cardio: Bool { info?.isCardio == true }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(label).font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Button(role: .destructive, action: remove) {
                    Image(systemName: "trash").frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Delete \(label.lowercased())")
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .bottom, spacing: 12) { numbers }
                VStack(spacing: 8) { numbers }
            }
            if !cardio {
                Picker("Set type", selection: typeBinding) {
                    ForEach(SetType.allCases, id: \.self) { t in Text(HistoryText.typeName(t)).tag(t) }
                }
                Picker("Reps in reserve", selection: rirBinding) {
                    Text("Not set").tag(-1)
                    ForEach(rirChoices, id: \.self) { n in Text("\(n)").tag(n) }
                }
            }
            Toggle("Done", isOn: doneBinding)
            Toggle("Pain", isOn: painBinding)
        }
        .padding(.vertical, 4)
    }
    @ViewBuilder private var numbers: some View {
        if cardio {
            CardioTimeStepper(seconds: set.reps) { v in change { $0.reps = v } }.frame(minWidth: 150)
            if info.map(Cardio.hasDistance) ?? true {
                CardioDistanceStepper(exercise: info, meters: set.distanceM, unit: unit) { v in
                    change { $0.distanceM = v.flatMap { $0 > 0 ? $0 : nil } }
                }
                .frame(minWidth: 150)
            }
        } else {
            weight.frame(minWidth: 150)
            reps.frame(minWidth: 150)
        }
    }
    private var weight: some View {
        NumberStepper(label: "\(info?.loading == .bodyweight ? "Added weight" : "Weight"), \(unit.rawValue)",
                      value: weightBinding, step: weightStep(unit, info))
    }
    private var reps: some View {
        NumberStepper(label: seconds ? "Seconds" : "Reps", value: repsBinding, step: seconds ? 5 : 1)
    }
    private var rirChoices: [Int] {
        var out = Array(0...5)
        if let rir = set.rir, !out.contains(rir) { out.append(rir) }
        return out.sorted()
    }
    private var weightBinding: Binding<Double> {
        Binding(get: { fromKg(set.weightKg, unit) }, set: { v in change { $0.weightKg = toKg(v, unit) } })
    }
    private var repsBinding: Binding<Double> {
        Binding(get: { Double(set.reps) }, set: { v in change { $0.reps = Int(v.rounded()) } })
    }
    private var typeBinding: Binding<SetType> {
        Binding(get: { set.type }, set: { v in change { $0.type = v } })
    }
    private var rirBinding: Binding<Int> {
        Binding(get: { set.rir ?? -1 }, set: { v in change { $0.rir = v < 0 ? nil : v } })
    }
    private var doneBinding: Binding<Bool> {
        Binding(get: { set.done }, set: { v in change { $0.done = v } })
    }
    private var painBinding: Binding<Bool> {
        Binding(get: { set.pain == true }, set: { v in change { $0.pain = v ? true : nil } })
    }
}
