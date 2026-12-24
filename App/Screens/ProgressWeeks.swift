import SwiftUI
import Charts
import PlatewiseKit

/// Workouts in each of the last 12 weeks against the weekly goal.
struct ProgressWeeksSection: View {
    let weeks: [ProgressWeek]
    let goal: Int

    @Environment(\.plateAccent) private var accent

    var body: some View {
        Section {
            Text("\(weeks.last?.count ?? 0) of \(plural(goal, "workout")) this week.")
            if let first = weeks.first?.id, let last = weeks.last?.id {
                chart(from: first.addingTimeInterval(-4 * 86_400), to: last.addingTimeInterval(4 * 86_400))
            }
            Text("Last 12 weeks. The dashed line is your weekly goal of \(goal).").font(.footnote).foregroundStyle(.secondary)
        } header: {
            ProgressHeading(text: "Workouts per Week")
        }
    }

    private func chart(from: Date, to: Date) -> some View {
        Chart {
            ForEach(weeks) { week in
                BarMark(x: .value("Week", week.id), y: .value("Workouts", week.count), width: .fixed(14))
                    .foregroundStyle(Theme.mark(accent))
                    .accessibilityLabel("Week of \(ProgressText.shortDay(week.id))")
                    .accessibilityValue(plural(week.count, "workout"))
            }
            RuleMark(y: .value("Weekly goal", goal))
                .foregroundStyle(Color.primary)
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                .accessibilityLabel("Weekly goal")
                .accessibilityValue(plural(goal, "workout"))
        }
        .chartXScale(domain: from...to)
        .chartYScale(domain: 0...max(goal + 1, weeks.map(\.count).max() ?? 0))
        .frame(height: 160)
        .accessibilityLabel("Workouts per week, last 12 weeks")
    }
}

struct ProgressRecordsSection: View {
    let records: [PersonalRecord]

    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            if records.isEmpty {
                Text("Records appear here when you beat an earlier best.").foregroundStyle(.secondary)
            } else {
                ForEach(records, id: \.self) { record in
                    NavigationLink(value: HistoryRoute(id: record.sessionId)) { row(record) }
                }
            }
        } header: {
            ProgressHeading(text: "Recent Records")
        }
    }

    private func row(_ r: PersonalRecord) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(model.name(r.exerciseId)).font(.headline)
            Text(what(r)).font(.subheadline).foregroundStyle(.secondary)
            Text(ProgressText.longDay(r.at.date)).font(.subheadline).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
    private func what(_ r: PersonalRecord) -> String {
        let ex = model.exercise(r.exerciseId)
        switch r.kind {
        case .e1rm: return "Estimated 1-rep max \(numText(ProgressText.estimate(r.value, model.unit))) \(model.unit.rawValue)"
        case .weight: return "Heaviest set: \(HistoryText.set(r.weightKg, r.reps, model.unit, ex))"
        case .reps where ex?.isCardio == true: return "Longest: \(clockText(r.value))"
        case .distance: return "Farthest: \(Cardio.distanceText(r.value, Cardio.distanceUnit(ex, model.unit)))"
        case .reps: return "Most reps: \(HistoryText.set(r.weightKg, r.reps, model.unit, ex))"
        }
    }
}
