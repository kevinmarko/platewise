import SwiftUI
import PlatewiseKit

/// One option in a single-choice list. The chosen one fills with the highlight and gets a mark.
struct ChoiceRow: View {
    let title: String
    let detail: String
    let isOn: Bool
    let action: () -> Void
    @Environment(\.plateAccent) private var accent

    var body: some View {
        let ink: Color = isOn ? Theme.onAccent(accent) : Color.primary
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(detail).font(.subheadline).opacity(0.75)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(isOn ? Theme.plate(accent) : Theme.field, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// A toggleable tag with a 44 point target.
struct ChoiceChip: View {
    let title: String
    let isOn: Bool
    let action: () -> Void
    @Environment(\.plateAccent) private var accent

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: isOn ? "checkmark" : "plus").accessibilityHidden(true)
                Text(title).multilineTextAlignment(.leading)
            }
            .font(.subheadline.weight(isOn ? .bold : .regular))
            .foregroundStyle(isOn ? Theme.onAccent(accent) : Color.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(isOn ? Theme.plate(accent) : Theme.field, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// The health questions, shared with Settings.
struct ScreeningForm: View {
    @Binding var answers: ScreeningAnswers
    /// Pass this to start with nothing chosen; it collects the numbers of the questions answered.
    var answered: Binding<Set<Int>>? = nil

    static let questions: [String] = [
        "Lately, have you had chest pain, fainting, unusual breathlessness, a racing or irregular heartbeat, or swollen ankles?",
        "Has a doctor told you that you have a heart, metabolic (such as diabetes) or kidney condition?",
        "Have you been active regularly over the last 3 months?",
        "Are you pregnant, or recovering from recent surgery?",
        "Are you under 18?",
    ]
    private static let keys: [WritableKeyPath<ScreeningAnswers, Bool>] = [\.symptoms, \.condition, \.active, \.pregnantOrSurgery, \.under18]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ForEach(0..<Self.questions.count, id: \.self) { (i: Int) in question(i) }
        }
    }

    private func question(_ i: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Self.questions[i]).fixedSize(horizontal: false, vertical: true)
            Picker(Self.questions[i], selection: selection(i)) {
                Text("Yes").tag(Bool?.some(true))
                Text("No").tag(Bool?.some(false))
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }

    private func selection(_ i: Int) -> Binding<Bool?> {
        Binding<Bool?>(
            get: {
                if let answered, !answered.wrappedValue.contains(i) { return nil }
                return answers[keyPath: Self.keys[i]]
            },
            set: { (new: Bool?) in
                guard let new else { return }
                answered?.wrappedValue.insert(i)
                if answers[keyPath: Self.keys[i]] != new {
                    var changed = answers
                    changed[keyPath: Self.keys[i]] = new
                    // A changed answer drops any earlier clinician clearance.
                    changed.clearedByClinician = nil
                    answers = changed
                }
            })
    }
}

struct EquipmentPicker: View {
    @Binding var equipment: [Equipment]

    private struct Preset: Identifiable {
        var id: String { name }
        let name: String
        let detail: String
        let items: [Equipment]
    }
    private static let presets: [Preset] = [
        Preset(name: "Full gym", detail: "Barbells, dumbbells, machines and cables", items: Equipment.allCases),
        Preset(name: "Home dumbbells", detail: "Dumbbells and a bench", items: [.bodyweight, .dumbbell, .bench]),
        Preset(name: "Barbell at home", detail: "Barbell, rack and a bench", items: [.bodyweight, .barbell, .bench]),
        Preset(name: "Bodyweight only", detail: "No equipment needed", items: [.bodyweight]),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Self.presets) { (p: Preset) in
                ChoiceRow(title: p.name, detail: p.detail, isOn: Set(p.items) == Set(equipment)) { equipment = p.items }
            }
            if !equipment.isEmpty { chips }
        }
    }

    private var chips: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Add or remove equipment").font(.subheadline).foregroundStyle(.secondary).padding(.top, 8)
            ChipColumns(items: Equipment.allCases.filter { $0 != .bodyweight }) { (e: Equipment) in
                ChoiceChip(title: e.label, isOn: equipment.contains(e)) { flip(e) }
            }
        }
    }

    private func flip(_ e: Equipment) {
        let had = equipment.contains(e)
        equipment = Equipment.allCases.filter { x in x == .bodyweight || (x == e ? !had : equipment.contains(x)) }
    }
}
