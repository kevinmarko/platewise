import SwiftUI
import PlatewiseKit

/// An exercise on Today. Opens to show why these numbers.
struct TodayExerciseRow: View {
    @Environment(AppModel.self) private var model
    let item: TodayItem

    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                Text(reason).font(.subheadline)
                if let ex = item.exercise {
                    NavigationLink("How to do \(ex.name)") { ExerciseDetailView(id: ex.id) }
                        .frame(minHeight: 44)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.exercise?.name ?? "Removed exercise").foregroundStyle(Color.primary)
                Text(item.line).font(.subheadline).foregroundStyle(Color.secondary)
            }
            .multilineTextAlignment(.leading)
            .frame(minHeight: 44)
        }
        .padding(.vertical, 6)
    }

    private var reason: String {
        item.prescription?.reason ?? "You choose the weight for this one."
    }
}

/// The lighter week in progress, or the suggestion to take one.
struct TodayLighterWeek: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let until = model.profile?.deloadUntil, until > nowMs() {
            VStack(alignment: .leading, spacing: 12) {
                Text("You are in a lighter week until \(until.date.formatted(.dateTime.month(.abbreviated).day())).")
                Button("End it early") { model.updateProfile { $0.deloadUntil = nil } }.buttonStyle(.secondary)
            }
        } else if let advice = model.deloadAdvice {
            VStack(alignment: .leading, spacing: 12) {
                Text("Time for a lighter week?").font(.plate(.headline)).accessibilityAddTraits(.isHeader)
                Text(advice.reason)
                Button("Take a lighter week", action: take).buttonStyle(.secondary)
                Button("Not now") { model.updateProfile { $0.deloadSnoozedAt = nowMs() } }
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
    }

    private func take() {
        model.updateProfile { p in
            p.deloadUntil = nowMs() + 7 * dayMs
            p.lastDeloadAt = nowMs()
        }
    }
}

/// Monday to Sunday, with a mark on the days trained.
struct TodayWeek: View {
    @Environment(AppModel.self) private var model

    private var days: [Date] {
        let monday = weekStart(nowMs()).date
        return (0..<7).map { Calendar.current.date(byAdding: .day, value: $0, to: monday) ?? monday }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("This week").font(.plate(.headline)).accessibilityAddTraits(.isHeader)
            HStack(spacing: 0) {
                ForEach(days, id: \.self) { (date: Date) in cell(date) }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            Text(summary)
        }
    }

    private func trained(_ date: Date) -> Bool {
        model.sessions.contains { Calendar.current.isDate($0.startedAt.date, inSameDayAs: date) }
    }

    private func cell(_ date: Date) -> some View {
        let done = trained(date)
        let today = Calendar.current.isDateInToday(date)
        return VStack(spacing: 6) {
            Text(date.formatted(.dateTime.weekday(.narrow)))
                .font(.subheadline.weight(today ? .heavy : .regular))
                .underline(today)
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(done ? Color.primary : Color.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(date.formatted(.dateTime.weekday(.wide)))\(today ? ", today" : ""): \(done ? "workout done" : "no workout")")
    }

    private var summary: String {
        let monday = weekStart(nowMs())
        let n = model.sessions.filter { $0.startedAt >= monday }.count
        let target = model.profile?.daysPerWeek ?? 3
        return n <= target ? "\(n) of \(plural(target, "workout")) this week" : "\(plural(n, "workout")) this week, \(target) planned"
    }
}
