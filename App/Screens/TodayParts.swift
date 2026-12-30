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
            HStack(spacing: 12) {
                if let ex = item.exercise { MovementThumbnail(exerciseId: ex.id) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.exercise?.name ?? "Removed exercise").font(.headline).foregroundStyle(Color.primary)
                    Text(item.line).font(.subheadline).foregroundStyle(Color.secondary)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(minHeight: 52)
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
                Button("End It Early") { model.updateProfile { $0.deloadUntil = nil } }.buttonStyle(.secondary)
            }
            .card()
        } else if let advice = model.deloadAdvice {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "Time for a Lighter Week?")
                Text(advice.reason)
                Button("Take a Lighter Week", action: take).buttonStyle(.secondary)
                Button("Not Now") { model.updateProfile { $0.deloadSnoozedAt = nowMs() } }
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .card()
        }
    }

    private func take() {
        model.updateProfile { p in
            p.deloadUntil = nowMs() + 7 * dayMs
            p.lastDeloadAt = nowMs()
        }
    }
}

/// Monday to Sunday as circles. A trained day fills with the highlight.
struct TodayWeek: View {
    @Environment(AppModel.self) private var model
    @Environment(\.plateAccent) private var accent
    @Environment(\.scenePhase) private var scenePhase

    private var days: [Date] {
        let monday = weekStart(nowMs()).date
        return (0..<7).map { Calendar.current.date(byAdding: .day, value: $0, to: monday) ?? monday }
    }

    var body: some View {
        // Read so the week, today's ring and the count are worked out again on return to the app, which may be on a new day.
        let _: ScenePhase = scenePhase
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(text: "This Week")
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 4) {
                    ForEach(days, id: \.self) { (date: Date) in cell(date) }
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                Text(summary).font(.subheadline).foregroundStyle(.secondary)
            }
            .card()
        }
    }

    /// History is newest first, so this stops at Monday instead of reading all of it.
    private var thisWeek: ArraySlice<Session> {
        let monday = weekStart(nowMs())
        return model.sessions.prefix { $0.startedAt >= monday }
    }

    private func trained(_ date: Date) -> Bool {
        thisWeek.contains { Calendar.current.isDate($0.startedAt.date, inSameDayAs: date) }
    }

    private func cell(_ date: Date) -> some View {
        let done = trained(date)
        let today = Calendar.current.isDateInToday(date)
        return Text(date.formatted(.dateTime.weekday(.narrow)))
            .font(.subheadline.weight(done || today ? .heavy : .regular))
            .foregroundStyle(done ? Theme.onAccent(accent) : Color.primary)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background {
                Circle().fill(done ? Theme.plate(accent) : Theme.field)
            }
            .overlay {
                if today { Circle().strokeBorder(Color.primary, lineWidth: 2) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(date.formatted(.dateTime.weekday(.wide)))\(today ? ", today" : ""): \(done ? "workout done" : "no workout")")
    }

    private var summary: String {
        let n = thisWeek.count
        let target = model.profile?.daysPerWeek ?? 3
        return n <= target ? "You worked out \(n) of \(target) times this week." : "You worked out \(n) times this week. You planned \(target)."
    }
}
