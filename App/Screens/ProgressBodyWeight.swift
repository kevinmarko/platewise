import SwiftUI
import Charts
import PlatewiseKit

/// Body weight: log it, see it, delete it. No goals and no judgement.
struct ProgressBodySection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.plateAccent) private var accent
    @State private var draft = ""
    @State private var deleted: BodyMetric?
    @State private var logged = 0
    @FocusState private var typing: Bool

    private var value: Double? {
        guard let v = Double(draft.replacingOccurrences(of: ",", with: ".")), v > 0, v < 1500 else { return nil }
        return v
    }

    var body: some View {
        Section {
            Text("Optional. Log it if you want to keep track.").font(.footnote).foregroundStyle(.secondary)
            form
            if let latest = model.bodyMetrics.last {
                Text("Latest: \(amount(latest)) on \(ProgressText.longDay(latest.at.date)).")
                chart
                ForEach(Array(model.bodyMetrics.suffix(3).reversed())) { metric in
                    ProgressBodyRow(metric: metric, unit: model.unit) { delete(metric) }
                }
                if model.bodyMetrics.count > 3 {
                    NavigationLink("All \(model.bodyMetrics.count) entries") { ProgressBodyList() }
                }
            }
            if let deleted {
                Button("Undo delete", systemImage: "arrow.uturn.backward") {
                    model.addBodyMetric(deleted.weightKg, at: deleted.at)
                    self.deleted = nil
                }
                .frame(minHeight: 44)
            }
            ProgressMeasurementsLink()
        } header: {
            ProgressHeading(text: "Body")
        }
    }

    private var form: some View {
        HStack(spacing: 12) {
            TextField("Weight in \(model.unit.rawValue)", text: $draft)
                .keyboardType(.decimalPad)
                .focused($typing)
                .textFieldStyle(.roundedBorder)
                .frame(minHeight: 44)
            Button("Log weight") { log() }
                .buttonStyle(.bordered)
                .disabled(value == nil)
        }
        .sensoryFeedback(.success, trigger: logged)
    }
    private func amount(_ m: BodyMetric) -> String { weightText(m.weightKg, model.unit) }
    private func shown(_ m: BodyMetric) -> Double { fromKg(m.weightKg, model.unit) }

    private var chart: some View {
        Chart {
            ForEach(model.bodyMetrics) { m in
                LineMark(x: .value("Date", m.at.date), y: .value("Body Weight", shown(m)))
                    .foregroundStyle(Theme.mark(accent))
                    .accessibilityHidden(true)
                PointMark(x: .value("Date", m.at.date), y: .value("Body Weight", shown(m)))
                    .foregroundStyle(Theme.mark(accent))
                    .symbolSize(30)
                    .accessibilityLabel(ProgressText.longDay(m.at.date))
                    .accessibilityValue(amount(m))
            }
        }
        .chartYScale(domain: ProgressText.domain(model.bodyMetrics.map { shown($0) }))
        // Room for the last date under the axis, which was cut to "…".
        .chartXScale(range: .plotDimension(endPadding: 40))
        .frame(height: 160)
        .accessibilityLabel("Body weight over time, in \(model.unit == .lb ? "pounds" : "kilograms")")
    }

    private func log() {
        guard let value else { return }
        model.addBodyMetric(toKg(value, model.unit))
        draft = ""
        typing = false
        deleted = nil
        logged += 1
    }
    private func delete(_ m: BodyMetric) {
        model.deleteBodyMetric(m.id)
        deleted = m
    }
}

struct ProgressBodyRow: View {
    let metric: BodyMetric
    let unit: WeightUnit
    let delete: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(weightText(metric.weightKg, unit)).monospacedDigit()
                Text(ProgressText.longDay(metric.at.date)).font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            Button(action: delete) {
                Image(systemName: "trash").frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Delete \(weightText(metric.weightKg, unit)) from \(ProgressText.longDay(metric.at.date))")
        }
        .swipeActions {
            Button("Delete", role: .destructive, action: delete)
        }
    }
}

struct ProgressBodyList: View {
    @Environment(AppModel.self) private var model
    @State private var deleted: BodyMetric?

    var body: some View {
        List {
            Group {
                if let deleted {
                    Button("Undo delete", systemImage: "arrow.uturn.backward") {
                        model.addBodyMetric(deleted.weightKg, at: deleted.at)
                        self.deleted = nil
                    }
                    .frame(minHeight: 44)
                }
                ForEach(Array(model.bodyMetrics.reversed())) { metric in
                    ProgressBodyRow(metric: metric, unit: model.unit) {
                        model.deleteBodyMetric(metric.id)
                        deleted = metric
                    }
                }
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .listStyle(.plain)
        .navigationTitle("Body Weight")
        .navigationBarTitleDisplayMode(.inline)
    }
}
