import SwiftUI
import Charts
import PlatewiseKit

/// "Am I getting stronger?": estimated 1-rep max for one lift over time.
struct ProgressStrengthSection: View {
    let lifts: [ProgressLift]

    @Environment(AppModel.self) private var model
    @State private var picked: String?
    /// Days shown; 0 is everything.
    @State private var range = 91

    private var lift: ProgressLift? { lifts.first { $0.id == picked } ?? lifts.first }
    private func shown(_ lift: ProgressLift) -> [ProgressPoint] {
        if range == 0 { return lift.points }
        let from = Date().addingTimeInterval(-Double(range) * 86_400)
        return lift.points.filter { $0.date >= from }
    }

    var body: some View {
        Section {
            if let lift {
                content(lift, points: shown(lift))
            } else {
                Text("Log a set with weight for 12 reps or fewer and its estimated 1-rep max will appear here.").foregroundStyle(.secondary)
            }
        } header: {
            ProgressHeading(text: "Am I getting stronger?")
        }
    }

    @ViewBuilder private func content(_ lift: ProgressLift, points: [ProgressPoint]) -> some View {
        Picker("Lift", selection: Binding(get: { lift.id }, set: { picked = $0 })) {
            ForEach(lifts) { l in Text(l.name).tag(l.id) }
        }
        .pickerStyle(.menu)
        Picker("Period", selection: $range) {
            Text("3M").tag(91).accessibilityLabel("3 months")
            Text("6M").tag(183).accessibilityLabel("6 months")
            Text("1Y").tag(365).accessibilityLabel("1 year")
            Text("All").tag(0)
        }
        .pickerStyle(.segmented)
        Text(ProgressText.trend(points, model.unit, allTime: range == 0))
        if !points.isEmpty {
            ProgressLiftChart(name: lift.name, points: points, unit: model.unit, exercise: model.exercise(lift.id))
                .id("\(lift.id) \(range)")
            Text(caption(lift, points)).font(.footnote).foregroundStyle(.secondary)
        }
    }
    private func caption(_ lift: ProgressLift, _ points: [ProgressPoint]) -> String {
        let each = model.exercise(lift.id)?.loading == .perHand ? " per dumbbell" : ""
        let marks = points.contains { $0.record } ? " Diamonds mark records." : ""
        return "Estimated 1-rep max\(each), worked out from your best set each session.\(marks)"
    }
}

struct ProgressLiftChart: View {
    let name: String
    let points: [ProgressPoint]
    let unit: WeightUnit
    let exercise: Exercise?

    @Environment(\.plateAccent) private var accent
    @State private var touched: Date?
    /// Kept after the finger lifts.
    @State private var selected: String?

    private var current: ProgressPoint? { points.first { $0.id == selected } ?? points.last }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let current { readout(current) }
            chart
        }
        .onChange(of: touched) { _, date in
            guard let date else { return }
            selected = points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }?.id
        }
    }

    private func value(_ p: ProgressPoint) -> String { "\(numText(ProgressText.estimate(p.kg, unit))) \(unit.rawValue)" }

    private func readout(_ p: ProgressPoint) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value(p)).font(.plate(.title2)).monospacedDigit()
            Text(ProgressText.longDay(p.date) + (p.record ? ", record" : "")).font(.subheadline).foregroundStyle(.secondary)
            Text("Best set: \(HistoryText.set(p.weightKg, p.reps, unit, exercise))").font(.subheadline).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var chart: some View {
        Chart {
            ForEach(points) { p in
                LineMark(x: .value("Date", p.date), y: .value("Estimated 1-rep max", ProgressText.estimate(p.kg, unit)))
                    .foregroundStyle(Theme.plate(accent))
                    .accessibilityHidden(true)
                PointMark(x: .value("Date", p.date), y: .value("Estimated 1-rep max", ProgressText.estimate(p.kg, unit)))
                    .foregroundStyle(p.record ? Color.primary : Theme.plate(accent))
                    .symbol(p.record ? BasicChartSymbolShape.diamond : BasicChartSymbolShape.circle)
                    .symbolSize(p.record ? 90 : 30)
                    .accessibilityLabel(ProgressText.longDay(p.date))
                    .accessibilityValue(p.record ? "\(value(p)), record" : value(p))
            }
            if let current {
                RuleMark(x: .value("Selected date", current.date))
                    .foregroundStyle(Color.secondary)
                    .accessibilityHidden(true)
            }
        }
        .chartYScale(domain: ProgressText.domain(points.map { ProgressText.estimate($0.kg, unit) }))
        .chartXSelection(value: $touched)
        .frame(height: 200)
        .accessibilityLabel("Estimated 1-rep max for \(name), in \(unit == .lb ? "pounds" : "kilograms")")
    }
}
