import SwiftUI
import PlatewiseKit

/// One month, Monday first. Trained days are a filled circle, today has a dashed ring, a dot marks a workout from Apple Health.
struct HistoryCalendar: View {
    @Binding var month: Date
    let byDay: [Date: [HistorySummary.Row]]
    /// Other apps' workouts.
    let health: [Date: [ExternalWorkout]]
    let open: ([HistorySummary.Row], [ExternalWorkout]) -> Void
    @Environment(\.plateAccent) private var accent
    @Environment(\.dynamicTypeSize) private var typeSize

    private struct Cell: Identifiable {
        let id: Int
        let date: Date?
        let number: Int
    }
    private var calendar: Calendar { Calendar.current }
    private var isCurrentMonth: Bool { calendar.isDate(month, equalTo: Date(), toGranularity: .month) || month > Date() }

    var body: some View {
        VStack(spacing: 8) {
            header
            // Plain rows, not LazyVGrid: a lazy grid inside a List row never settles on a height and UIKit stops the app.
            VStack(spacing: 2) {
                HStack(spacing: 0) {
                    ForEach(weekdays) { day in weekday(day).frame(maxWidth: .infinity) }
                }
                ForEach(weeks) { week in
                    HStack(spacing: 0) {
                        ForEach(week.cells) { cell in dayView(cell).frame(maxWidth: .infinity) }
                    }
                }
            }
            // Seven columns cannot grow without limit.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            if health.keys.contains(where: { calendar.isDate($0, equalTo: month, toGranularity: .month) }) { key }
        }
    }

    private var key: some View {
        HStack(spacing: 6) {
            Circle().fill(Color.primary).frame(width: 6, height: 6)
            Text("From Apple Health").font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private var header: some View {
        if typeSize.isAccessibilitySize {
            // Between the arrows the month broke mid-word, so it gets the whole width.
            VStack(spacing: 0) {
                title
                HStack {
                    previousArrow
                    Spacer()
                    nextArrow
                }
            }
        } else {
            HStack {
                previousArrow
                Spacer()
                title
                Spacer()
                nextArrow
            }
        }
    }
    private var title: some View {
        Text(HistoryText.month(month))
            .font(.plate(.headline))
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .accessibilityAddTraits(.isHeader)
    }
    private var previousArrow: some View { arrow("chevron.left", "Previous month", -1) }
    private var nextArrow: some View { arrow("chevron.right", "Next month", 1).disabled(isCurrentMonth) }
    private func arrow(_ icon: String, _ label: String, _ step: Int) -> some View {
        Button {
            if let next = calendar.date(byAdding: .month, value: step, to: month) { month = next }
        } label: {
            Image(systemName: icon).font(.headline).frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
    }

    private struct Weekday: Identifiable { let id: Int; let symbol: String }
    private var weekdays: [Weekday] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        // Symbols start on Sunday; the week here starts on Monday.
        return (0..<7).map { Weekday(id: $0 - 7, symbol: symbols[($0 + 1) % 7]) }
    }
    private func weekday(_ day: Weekday) -> some View {
        Text(day.symbol).font(.caption.weight(.semibold)).foregroundStyle(.secondary).accessibilityHidden(true)
    }

    private struct Week: Identifiable { let id: Int; let cells: [Cell] }
    private var weeks: [Week] {
        var all = cells
        while all.count % 7 != 0 { all.append(Cell(id: all.count, date: nil, number: 0)) }
        return (0..<(all.count / 7)).map { w in Week(id: w, cells: Array(all[(w * 7)..<(w * 7 + 7)])) }
    }
    private var cells: [Cell] {
        let lead = (calendar.component(.weekday, from: month) + 5) % 7
        let length = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        var out: [Cell] = (0..<lead).map { Cell(id: $0, date: nil, number: 0) }
        for n in 1...length {
            let date = calendar.date(byAdding: .day, value: n - 1, to: month)
            out.append(Cell(id: lead + n - 1, date: date.map { calendar.startOfDay(for: $0) }, number: n))
        }
        return out
    }

    @ViewBuilder private func dayView(_ cell: Cell) -> some View {
        if let date = cell.date {
            let rows = byDay[date] ?? []
            let others = health[date] ?? []
            let today = calendar.isDateInToday(date)
            if rows.isEmpty && others.isEmpty {
                circle(cell.number, trained: false, today: today)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spoken(date, today: today, count: 0, others: 0))
            } else {
                Button { open(rows, others) } label: { circle(cell.number, trained: !rows.isEmpty, today: today, dot: !others.isEmpty) }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(spoken(date, today: today, count: rows.count, others: others.count))
            }
        } else {
            Color.clear.frame(height: 44).accessibilityHidden(true)
        }
    }
    private func circle(_ number: Int, trained: Bool, today: Bool, dot: Bool = false) -> some View {
        Text("\(number)")
            .font(trained ? .body.weight(.bold) : .body)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(trained ? Theme.onAccent(accent) : Color.primary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background {
                if trained { Circle().fill(Theme.plate(accent)).padding(2) }
            }
            .overlay {
                if today { Circle().strokeBorder(Color.primary, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])) }
            }
            .overlay(alignment: .bottom) {
                if dot { Circle().fill(trained ? Theme.onAccent(accent) : Color.primary).frame(width: 6, height: 6).padding(.bottom, 5) }
            }
            .contentShape(Rectangle())
    }
    private func spoken(_ date: Date, today: Bool, count: Int, others: Int) -> String {
        var out = date.formatted(.dateTime.month(.wide).day())
        if today { out += ", today" }
        if count > 0 { out += ", trained, \(plural(count, "workout"))" }
        if others > 0 { out += ", \(plural(others, "workout")) from Apple Health" }
        return out
    }
}
