import SwiftUI
import PlatewiseKit

/// One month, Monday first. Trained days are a filled circle, today has a dashed ring.
struct HistoryCalendar: View {
    @Binding var month: Date
    let byDay: [Date: [HistorySummary.Row]]
    let open: ([HistorySummary.Row]) -> Void
    @Environment(\.plateAccent) private var accent

    private struct Cell: Identifiable {
        let id: Int
        let date: Date?
        let number: Int
    }
    private var calendar: Calendar { Calendar.current }
    private var columns: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 0), count: 7) }
    private var isCurrentMonth: Bool { calendar.isDate(month, equalTo: Date(), toGranularity: .month) || month > Date() }

    var body: some View {
        VStack(spacing: 8) {
            header
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(weekdays) { day in weekday(day) }
                ForEach(cells) { cell in dayView(cell) }
            }
            // Seven columns cannot grow without limit.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
    }

    private var header: some View {
        HStack {
            arrow("chevron.left", "Previous month", -1)
            Spacer()
            Text(HistoryText.month(month))
                .font(.plate(.headline))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            arrow("chevron.right", "Next month", 1)
                .disabled(isCurrentMonth)
        }
    }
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
            let today = calendar.isDateInToday(date)
            if rows.isEmpty {
                circle(cell.number, trained: false, today: today)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spoken(date, today: today, count: 0))
            } else {
                Button { open(rows) } label: { circle(cell.number, trained: true, today: today) }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(spoken(date, today: today, count: rows.count))
            }
        } else {
            Color.clear.frame(height: 44).accessibilityHidden(true)
        }
    }
    private func circle(_ number: Int, trained: Bool, today: Bool) -> some View {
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
            .contentShape(Rectangle())
    }
    private func spoken(_ date: Date, today: Bool, count: Int) -> String {
        var out = date.formatted(.dateTime.month(.wide).day())
        if today { out += ", today" }
        if count > 0 { out += ", trained, \(plural(count, "workout"))" }
        return out
    }
}
