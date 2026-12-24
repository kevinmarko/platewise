import SwiftUI
import PlatewiseKit

/// The places you train, listed in Settings.
struct SettingsPlaces: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            if model.places.count > 1 {
                Picker("Training at", selection: chosen) {
                    ForEach(model.places) { (p: Place) in Text(p.name).tag(p.id) }
                }
            }
            ForEach(model.places) { (place: Place) in
                NavigationLink {
                    PlaceEditor(id: place.id)
                } label: {
                    PlaceRow(place: place, current: model.places.count > 1 && place.id == model.currentPlace?.id)
                }
            }
            if model.places.count < Profile.maxPlaces {
                Button {
                    model.addPlace()
                } label: {
                    Label("Add a Place", systemImage: "plus").frame(minHeight: 44)
                }
            }
        } header: {
            Text("Where You Train")
        } footer: {
            Text("Exercises and suggested weights follow the place you are training at.")
        }
    }

    private var chosen: Binding<String> {
        Binding(get: { model.currentPlace?.id ?? "" }, set: { model.selectPlace($0) })
    }
}

private struct PlaceRow: View {
    let place: Place
    let current: Bool
    @Environment(\.plateAccent) private var accent

    private var summary: String {
        let kit = place.equipment.filter { $0 != .bodyweight }
        return kit.isEmpty ? "No equipment" : kit.map(\.label).joined(separator: ", ")
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(place.name).font(.headline)
                Text(summary).font(.subheadline).foregroundStyle(.secondary)
                if current { Text("Training here now").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.mark(accent)) }
            }
            Spacer(minLength: 0)
            if current {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.mark(accent)).accessibilityHidden(true)
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}

/// One place: its name, equipment and, if you like, the exact weights there.
struct PlaceEditor: View {
    let id: String
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name: String = ""
    @State private var deleting: Bool = false

    private var place: Place? { model.places.first { $0.id == id } }

    var body: some View {
        Form {
            if let place {
                Group { sections(place) }
                    .listRowBackground(Theme.card)
            }
        }
        .appScreen()
        .navigationTitle(place?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { name = place?.name ?? "" }
        .onChange(of: name) { _, new in
            guard let place, new != place.name else { return }
            model.changePlace(id) { $0.name = new }
        }
        .confirmationDialog("Delete this place?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete This Place", role: .destructive) {
                dismiss()
                model.deletePlace(id)
            }
        } message: {
            Text("Your routines and workouts stay.")
        }
    }

    @ViewBuilder private func sections(_ place: Place) -> some View {
        Section("Name") {
            TextField("Name", text: $name).frame(minHeight: 44)
        }
        Section("Equipment") {
            EquipmentPicker(equipment: equipment)
        }
        if place.equipment.contains(.barbell) { PlaceBarbell(place: place) }
        if place.equipment.contains(.dumbbell) { PlaceDumbbells(place: place) }
        actions
    }

    private var equipment: Binding<[Equipment]> {
        Binding(get: { place?.equipment ?? [] }, set: { new in model.changePlace(id) { $0.equipment = new } })
    }

    @ViewBuilder private var actions: some View {
        if model.places.count > 1 {
            Section {
                if model.currentPlace?.id != id {
                    Button("Train Here") { model.selectPlace(id) }.frame(minHeight: 44)
                }
                Button("Delete This Place", role: .destructive) { deleting = true }.frame(minHeight: 44)
            }
        }
    }
}

private struct PlaceBarbell: View {
    let place: Place
    @Environment(AppModel.self) private var model

    private var unit: WeightUnit { model.unit }

    var body: some View {
        Section {
            NumberStepper(label: "Bar weight (\(unit.rawValue))", value: bar, step: unit == .lb ? 5 : 2.5, range: 0...200)
                .id(unit)
            if place.plates == nil { smallestPicker }
            Toggle("List my plates", isOn: listed)
            if place.plates != nil {
                ForEach(sizes, id: \.self) { (size: Double) in plateRow(size) }
            }
        } header: {
            Text("Barbell")
        } footer: {
            Text(footer)
        }
    }

    private var footer: String {
        guard let plates = place.plates else { return "List your plates to get only weights you can load." }
        return plates.isEmpty ? "No plates chosen yet, so any plates are assumed." : "A pair is one plate for each end of the bar."
    }

    private var bar: Binding<Double> {
        Binding(get: { fromKg(place.barKg, unit) }, set: { (v: Double) in
            let kg = toKg(v, unit)
            model.changePlace(place.id) { $0.barKg = kg }
        })
    }

    // MARK: Smallest plate, when the plates are not listed

    private var choices: [Double] {
        plateSizes(unit).filter { $0 <= (unit == .lb ? 10 : 5) }.reversed()
    }
    /// The matching choice, or 0 when the saved plate is none of them.
    private var smallest: Double {
        let saved = fromKg(place.smallestPlateKg, unit)
        return choices.first { abs($0 - saved) < 0.03 } ?? 0
    }
    private var smallestChoice: Binding<Double> {
        Binding(get: { smallest }, set: { (v: Double) in
            guard v > 0 else { return }
            let kg = toKg(v, unit)
            model.changePlace(place.id) { $0.smallestPlateKg = kg }
        })
    }
    private var smallestPicker: some View {
        Picker("Smallest plate you have", selection: smallestChoice) {
            if smallest == 0 {
                Text(weightText(place.smallestPlateKg, unit)).tag(0.0)
            }
            ForEach(choices, id: \.self) { (v: Double) in Text("\(numText(v)) \(unit.rawValue)").tag(v) }
        }
    }

    // MARK: Listed plates

    private var listed: Binding<Bool> {
        Binding(get: { place.plates != nil }, set: { (on: Bool) in
            let least = fromKg(place.smallestPlateKg, unit)
            let start = plateSizes(unit).filter { $0 >= least - 0.01 }.map { PlatePairs(kg: toKg($0, unit), pairs: 2) }
            model.changePlace(place.id) { $0.plates = on ? start : nil }
        })
    }
    /// The usual sizes, and any listed while the other unit was in use.
    private var sizes: [Double] {
        let usual = plateSizes(unit)
        let others = (place.plates ?? []).map { fromKg($0.kg, unit) }.filter { v in !usual.contains { abs($0 - v) < 0.03 } }
        return (usual + others).sorted(by: >)
    }
    private func pairs(_ size: Double) -> Binding<Int> {
        Binding(get: {
            place.plates?.first { abs(fromKg($0.kg, unit) - size) < 0.03 }?.pairs ?? 0
        }, set: { (n: Int) in
            var list = place.plates ?? []
            let kg = list.first { abs(fromKg($0.kg, unit) - size) < 0.03 }?.kg ?? toKg(size, unit)
            list.removeAll { $0.kg == kg }
            if n > 0 { list.append(PlatePairs(kg: kg, pairs: n)) }
            list.sort { $0.kg > $1.kg }
            model.changePlace(place.id) { $0.plates = list }
        })
    }
    private func plateRow(_ size: Double) -> some View {
        let count = pairs(size)
        return Stepper(value: count, in: 0...10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(numText(size)) \(unit.rawValue)")
                Text(plural(count.wrappedValue, "pair")).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 44)
    }
}

private struct PlaceDumbbells: View {
    let place: Place
    @Environment(AppModel.self) private var model
    @State private var other: Double = 0
    @ScaledMetric private var chipWidth: CGFloat = 88

    private var unit: WeightUnit { model.unit }

    var body: some View {
        Section {
            Toggle("List my dumbbells", isOn: listed)
            if place.dumbbellsKg != nil {
                chips
                NumberStepper(label: "Another weight (\(unit.rawValue))", value: $other, step: unit == .lb ? 5 : 2, range: 0...300)
                    .id(unit)
                Button("Add Weight", action: addOther)
                    .frame(minHeight: 44)
                    .disabled(!(other > 0))
            }
        } header: {
            Text("Dumbbells")
        } footer: {
            Text(footer)
        }
    }

    private var footer: String {
        guard let list = place.dumbbellsKg else { return "List your dumbbells to get only weights you have." }
        return list.isEmpty ? "Tap each weight you have. Until then, any weight can be suggested." : "Suggestions use only these. Each number is one dumbbell."
    }

    private var listed: Binding<Bool> {
        Binding(get: { place.dumbbellsKg != nil }, set: { (on: Bool) in
            model.changePlace(place.id) { $0.dumbbellsKg = on ? [] : nil }
        })
    }

    private var usual: [Double] {
        if unit == .lb { return [2.5, 5, 7.5, 10, 12.5, 15, 17.5, 20, 22.5, 25, 27.5, 30, 35, 40, 45, 50, 55, 60, 65, 70, 75, 80, 85, 90, 95, 100] }
        return [1, 2, 2.5, 3, 4, 5, 6, 7, 7.5, 8, 9, 10, 12, 12.5, 14, 15, 16, 17.5, 18, 20, 22, 22.5, 24, 25, 26, 28, 30, 32, 34, 36, 38, 40]
    }
    private var sizes: [Double] {
        let others = (place.dumbbellsKg ?? []).map { fromKg($0, unit) }.filter { v in !usual.contains { abs($0 - v) < 0.06 } }
        return (usual + others).sorted()
    }
    private func has(_ size: Double) -> Bool {
        (place.dumbbellsKg ?? []).contains { abs(fromKg($0, unit) - size) < 0.06 }
    }

    private var chips: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: chipWidth), spacing: 8)], spacing: 8) {
            ForEach(sizes, id: \.self) { (size: Double) in
                ChoiceChip(title: numText(size), isOn: has(size)) { flip(size) }
                    .accessibilityLabel("\(numText(size)) \(unit.rawValue)")
            }
        }
    }

    private func flip(_ size: Double) {
        var list = place.dumbbellsKg ?? []
        if has(size) { list.removeAll { abs(fromKg($0, unit) - size) < 0.06 } } else { list.append(toKg(size, unit)) }
        model.changePlace(place.id) { $0.dumbbellsKg = list }
    }

    private func addOther() {
        if !has(other) { flip(other) }
        other = 0
    }
}

/// Which place you are at, near the start of a workout. Only there when you have more than one.
struct TodayPlacePicker: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.places.count > 1, let current = model.currentPlace {
            Menu {
                Picker("Where You Train", selection: chosen) {
                    ForEach(model.places) { (p: Place) in Text(p.name).tag(p.id) }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "mappin.and.ellipse").accessibilityHidden(true)
                    Text("At \(current.name)")
                    Image(systemName: "chevron.up.chevron.down").font(.footnote).accessibilityHidden(true)
                }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Where you train: \(current.name)")
            .accessibilityHint("Changes the exercises and weights you are offered")
        }
    }

    private var chosen: Binding<String> {
        Binding(get: { model.currentPlace?.id ?? "" }, set: { model.selectPlace($0) })
    }
}
