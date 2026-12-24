import SwiftUI
import Charts
import PlatewiseKit

/// The row in the body section on Progress that leads to the measurements.
struct ProgressMeasurementsLink: View {
    var body: some View {
        NavigationLink {
            ProgressMeasurementsScreen()
        } label: {
            Text("Body Measurements").frame(minHeight: 44)
        }
    }
}

struct ProgressMeasurementsScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            Section {
                ForEach(MeasurementKind.allCases) { (kind: MeasurementKind) in
                    row(kind)
                }
            } footer: {
                Text("All optional. Enter the numbers yourself. Lengths are in \(BodyMeasurements.unitName(.waist, model.unit, spoken: true)), following your weight unit.")
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .listStyle(.insetGrouped)
        .navigationTitle("Body Measurements")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ kind: MeasurementKind) -> some View {
        NavigationLink {
            ProgressMeasurementScreen(kind: kind)
        } label: {
            LabeledContent(kind.label, value: latest(kind))
                .frame(minHeight: 44)
        }
        .accessibilityLabel("\(kind.label), \(latest(kind, spoken: true))")
    }

    private func latest(_ kind: MeasurementKind, spoken: Bool = false) -> String {
        guard let entry = model.latestMeasurement(kind) else { return "No entries" }
        return BodyMeasurements.text(entry.value, kind, model.unit, spoken: spoken)
    }
}

/// One measurement: add an entry, see the change and the chart, delete from the history.
struct ProgressMeasurementScreen: View {
    let kind: MeasurementKind
    @Environment(AppModel.self) private var model
    @State private var deleted: BodyMeasurement?

    var body: some View {
        let entries = model.measurements(kind)
        List {
            Group {
                ProgressMeasurementForm(kind: kind) { deleted = nil }
                if entries.isEmpty {
                    Text("Your entries, the change and a chart will show here.")
                        .foregroundStyle(.secondary)
                } else {
                    ProgressMeasurementSummary(kind: kind, entries: entries)
                }
                history(entries)
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(kind.label)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private func history(_ entries: [BodyMeasurement]) -> some View {
        if !entries.isEmpty || deleted != nil {
            Section {
                if let deleted {
                    Button("Undo Delete", systemImage: "arrow.uturn.backward") {
                        model.restoreBodyMeasurement(deleted)
                        self.deleted = nil
                    }
                    .frame(minHeight: 44)
                }
                ForEach(Array(entries.reversed())) { (entry: BodyMeasurement) in
                    ProgressMeasurementRow(entry: entry, unit: model.unit) {
                        model.deleteBodyMeasurement(entry.id)
                        deleted = entry
                    }
                }
            } header: {
                ProgressHeading(text: "History")
            }
        }
    }
}

private struct ProgressMeasurementForm: View {
    let kind: MeasurementKind
    let logged: () -> Void
    @Environment(AppModel.self) private var model
    @State private var draft = ""
    /// nil means today, even if the screen stays open past midnight.
    @State private var picked: Date?
    @State private var count = 0
    @FocusState private var typing: Bool

    private var value: Double? { BodyMeasurements.value(typed: draft, kind, model.unit) }
    private var prompt: String { "\(kind.label) in \(BodyMeasurements.unitName(kind, model.unit, spoken: true))" }
    private var day: Binding<Date> {
        Binding(get: { picked ?? Date() }, set: { (date: Date) in picked = date })
    }

    var body: some View {
        Section {
            TextField(prompt, text: $draft)
                .keyboardType(.decimalPad)
                .focused($typing)
                .textFieldStyle(.roundedBorder)
                .frame(minHeight: 44)
                .accessibilityLabel(prompt)
            DatePicker("Date", selection: day, in: ...Date(), displayedComponents: .date)
                .frame(minHeight: 44)
            Button("Log Measurement") { log() }
                .buttonStyle(.primary)
                .disabled(value == nil)
                .sensoryFeedback(.success, trigger: count)
        }
    }

    private func log() {
        guard let value else { return }
        model.addBodyMeasurement(kind, value, at: picked?.ms ?? nowMs())
        draft = ""
        picked = nil
        typing = false
        count += 1
        logged()
    }
}

/// The latest value, what changed, and the chart. Words only: no colour for up or down.
private struct ProgressMeasurementSummary: View {
    let kind: MeasurementKind
    /// Oldest first, never empty.
    let entries: [BodyMeasurement]
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            if let latest = entries.last {
                Text("Latest: \(BodyMeasurements.text(latest.value, kind, model.unit)) on \(ProgressText.longDay(latest.at.date)).")
                    .accessibilityLabel("Latest: \(BodyMeasurements.text(latest.value, kind, model.unit, spoken: true)) on \(ProgressText.longDay(latest.at.date)).")
            }
            changes
            ProgressMeasurementChart(kind: kind, entries: entries, unit: model.unit)
        } header: {
            ProgressHeading(text: "Change")
        }
    }

    private var changes: some View {
        let shown: [String] = lines(spoken: false)
        let spoken: [String] = lines(spoken: true)
        return VStack(alignment: .leading, spacing: 6) {
            ForEach(shown, id: \.self) { (line: String) in Text(line) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken.joined(separator: " "))
    }

    private func lines(spoken: Bool) -> [String] {
        BodyMeasurements.changeLines(entries, model.unit, spoken: spoken) { (date: Date) -> String in ProgressText.longDay(date) }
    }
}

private struct ProgressMeasurementChart: View {
    let kind: MeasurementKind
    let entries: [BodyMeasurement]
    let unit: WeightUnit
    @Environment(\.plateAccent) private var accent

    private func number(_ entry: BodyMeasurement) -> Double { BodyMeasurements.shown(entry.value, kind, unit) }

    var body: some View {
        Chart {
            ForEach(entries) { (entry: BodyMeasurement) in
                LineMark(x: .value("Date", entry.at.date), y: .value(kind.label, number(entry)))
                    .foregroundStyle(Theme.mark(accent))
                    .accessibilityHidden(true)
                PointMark(x: .value("Date", entry.at.date), y: .value(kind.label, number(entry)))
                    .foregroundStyle(Theme.mark(accent))
                    .symbolSize(30)
                    .accessibilityLabel(ProgressText.longDay(entry.at.date))
                    .accessibilityValue(BodyMeasurements.text(entry.value, kind, unit, spoken: true))
            }
        }
        .chartYScale(domain: ProgressText.domain(entries.map { number($0) }))
        // Room for the last date under the axis.
        .chartXScale(range: .plotDimension(endPadding: 40))
        .frame(height: 160)
        // Axis dates larger than this are cut off to a letter or two. The history below says each one in full.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityLabel("\(kind.label) over time, in \(BodyMeasurements.unitName(kind, unit, spoken: true))")
    }
}

private struct ProgressMeasurementRow: View {
    let entry: BodyMeasurement
    let unit: WeightUnit
    let delete: () -> Void

    private var text: String { BodyMeasurements.text(entry.value, entry.kind, unit) }
    private var spoken: String { BodyMeasurements.text(entry.value, entry.kind, unit, spoken: true) }
    private var day: String { ProgressText.longDay(entry.at.date) }

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(text).monospacedDigit()
                Text(day).font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(spoken), \(day)")
            Spacer()
            Button(action: delete) {
                Image(systemName: "trash").frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Delete \(spoken) from \(day)")
        }
        .swipeActions {
            Button("Delete", role: .destructive, action: delete)
        }
    }
}
