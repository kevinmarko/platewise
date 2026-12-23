import PlatewiseKit
import SwiftUI
import WidgetKit

/// Monday to Sunday: a filled circle for a day with a workout, a ring otherwise, and a bar under today.
struct DayMarks: View {
    let week: WidgetSnapshot.Week
    let color: Color
    var letters: Bool = true

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<7, id: \.self) { i in day(i) }
        }
        .accessibilityHidden(true)
    }
    private func day(_ i: Int) -> some View {
        VStack(spacing: 2) {
            if letters { Text(letter(i)).font(.caption2).foregroundStyle(.secondary).lineLimit(1) }
            mark(i).frame(width: 13, height: 13)
            Capsule().frame(width: 10, height: 2).opacity(i == week.today ? 1 : 0)
        }
        .frame(maxWidth: .infinity)
    }
    @ViewBuilder private func mark(_ i: Int) -> some View {
        if week.trained[i] {
            Circle().fill(color).widgetAccentable()
        } else {
            Circle().strokeBorder(Color.secondary, lineWidth: 1.5)
        }
    }
    /// veryShortWeekdaySymbols starts on Sunday.
    private func letter(_ i: Int) -> String {
        let symbols = Calendar.current.veryShortWeekdaySymbols
        return symbols.count == 7 ? symbols[(i + 1) % 7] : ""
    }
}

func weekSentence(_ week: WidgetSnapshot.Week, _ goal: Int) -> String {
    "\(week.done) of \(plural(goal, "workout")) this week"
}
/// For VoiceOver: the count and the days, which the shapes show.
func weekSpoken(_ week: WidgetSnapshot.Week, _ goal: Int) -> String {
    let names = Calendar.current.weekdaySymbols
    let days = names.count == 7 ? (0..<7).filter { week.trained[$0] }.map { names[($0 + 1) % 7] } : []
    let base = weekSentence(week, goal)
    return days.isEmpty ? base : "\(base). Trained \(days.joined(separator: ", "))"
}

/// The week in a Home Screen widget.
struct WeekSection: View {
    let snapshot: WidgetSnapshot
    let date: Date
    var body: some View {
        let week = snapshot.week(at: date)
        VStack(alignment: .leading, spacing: 6) {
            Text("\(week.done) of \(snapshot.weeklyGoal)").font(.widgetPlate(.title)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text("workouts this week").font(.caption).foregroundStyle(.secondary).lineLimit(2)
            if snapshot.active != nil { Text("Workout in progress").font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8) }
            DayMarks(week: week, color: widgetPlate(snapshot.accent))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(snapshot.active == nil ? weekSpoken(week, snapshot.weeklyGoal) : "Workout in progress. \(weekSpoken(week, snapshot.weeklyGoal))")
    }
}

private struct WeekCircular: View {
    let snapshot: WidgetSnapshot
    let date: Date
    var body: some View {
        let week = snapshot.week(at: date)
        let goal = max(1, snapshot.weeklyGoal)
        Gauge(value: Double(min(week.done, goal)), in: 0...Double(goal)) {
            Image(systemName: "dumbbell.fill")
        } currentValueLabel: {
            if snapshot.active != nil {
                Image(systemName: "timer")
            } else {
                Text("\(week.done)/\(goal)")
            }
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .accessibilityLabel(snapshot.active == nil ? weekSpoken(week, goal) : "Workout in progress. \(weekSpoken(week, goal))")
    }
}

private struct WeekRectangular: View {
    let snapshot: WidgetSnapshot
    let date: Date
    var body: some View {
        let week = snapshot.week(at: date)
        VStack(alignment: .leading, spacing: 2) {
            Text(snapshot.active == nil ? "This week: \(week.done) of \(snapshot.weeklyGoal)" : "Workout in progress")
                .font(.headline).lineLimit(1).minimumScaleFactor(0.7).widgetAccentable()
            DayMarks(week: week, color: .primary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(snapshot.active == nil ? weekSpoken(week, snapshot.weeklyGoal) : "Workout in progress. \(weekSpoken(week, snapshot.weeklyGoal))")
    }
}

struct ThisWeekView: View {
    let entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family
    var body: some View {
        WidgetFrame(entry: entry) { snapshot in content(snapshot) }
            .widgetURL(nextLink(entry.snapshot))
    }
    @ViewBuilder private func content(_ snapshot: WidgetSnapshot) -> some View {
        switch family {
        case .accessoryCircular: WeekCircular(snapshot: snapshot, date: entry.date)
        case .accessoryRectangular: WeekRectangular(snapshot: snapshot, date: entry.date)
        case .accessoryInline: Text(snapshot.active == nil ? weekSentence(snapshot.week(at: entry.date), snapshot.weeklyGoal) : "Workout in progress")
        default: WeekSection(snapshot: snapshot, date: entry.date)
        }
    }
}

struct ThisWeekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PlatewiseWeek", provider: SnapshotProvider()) { entry in
            ThisWeekView(entry: entry)
        }
        .configurationDisplayName("This week")
        .description("Your workouts this week against your goal.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct NextAndWeekView: View {
    let entry: SnapshotEntry
    var body: some View {
        WidgetFrame(entry: entry) { snapshot in content(snapshot) }
            .widgetURL(nextLink(entry.snapshot))
    }
    private func content(_ snapshot: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            NextWorkoutSection(snapshot: snapshot, rows: 5)
            Spacer(minLength: 0)
            Divider()
            routineLink(snapshot)
            WeekSection(snapshot: snapshot, date: entry.date)
        }
    }
    /// A second tap target, for looking over the routine first.
    @ViewBuilder private func routineLink(_ snapshot: WidgetSnapshot) -> some View {
        if snapshot.active == nil, let next = snapshot.next {
            Link(destination: DeepLink.routine(next.routineId).url) {
                Label("See routine", systemImage: "list.bullet.rectangle").font(.caption.weight(.semibold))
            }
        }
    }
}

struct NextAndWeekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PlatewiseBoth", provider: SnapshotProvider()) { entry in
            NextAndWeekView(entry: entry)
        }
        .configurationDisplayName("Next workout and week")
        .description("What is next, and how your week is going.")
        .supportedFamilies([.systemLarge])
    }
}
