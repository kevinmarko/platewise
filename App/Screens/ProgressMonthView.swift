import SwiftUI
import PlatewiseKit

/// The two ways into looking back, on the Progress tab.
struct ProgressReviewSection: View {
    var body: some View {
        Section {
            NavigationLink { MonthlySummaryView() } label: {
                row("Monthly Summary", "A month next to the one before it.")
            }
            NavigationLink { RoutineProgressView() } label: {
                row("Routine Progress", "How each exercise in a routine has moved.")
            }
        } header: {
            ProgressHeading(text: "Look Back")
        }
    }
    private func row(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.headline)
            Text(detail).font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// One month's numbers, each next to the month before.
struct MonthlySummaryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    /// The first day of the month shown; nil is this month.
    @State private var picked: Date?
    @State private var months: [Date] = []
    @State private var review: MonthReview?

    private var month: Date { picked ?? months.first ?? Date() }

    var body: some View {
        List {
            Group {
                if let review {
                    top(review)
                    if review.emptyText == nil { details(review) }
                }
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .listStyle(.insetGrouped)
        .navigationTitle("Monthly Summary")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: picked, initial: true) { _, _ in rebuild() }
        .onChange(of: model.sessions) { _, _ in rebuild() }
        .onChange(of: model.library) { _, _ in rebuild() }
        .onChange(of: model.unit) { _, _ in rebuild() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { rebuild() } }
    }

    private func rebuild() {
        let now = nowMs()
        months = MonthReview.months(sessions: model.sessions, now: now)
        review = MonthReview(month: month, sessions: model.sessions, library: model.library, unit: model.unit,
                             now: now, records: HistoryRecords.all(model))
    }

    private func top(_ review: MonthReview) -> some View {
        Section {
            Picker("Month", selection: Binding(get: { month }, set: { picked = $0 })) {
                ForEach(months, id: \.self) { m in Text(HistoryText.month(m)).tag(m) }
            }
            .pickerStyle(.menu)
            if let empty = review.emptyText {
                Text(empty)
            } else {
                Text(review.comparisonText).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private func details(_ review: MonthReview) -> some View {
        Section {
            ForEach(review.totals) { item in MonthTotalRow(item: item) }
        } header: {
            ProgressHeading(text: review.heading)
        }
        if !review.muscles.isEmpty {
            Section {
                ForEach(review.muscles) { item in MonthListRow(item: item) }
            } header: {
                ProgressHeading(text: "Most Trained Muscles")
            } footer: {
                Text("A set counts once for each main muscle and half for each helper.")
            }
        }
        if !review.exercises.isEmpty {
            Section {
                ForEach(review.exercises) { item in MonthListRow(item: item) }
            } header: {
                ProgressHeading(text: "Most Done Exercises")
            }
        }
    }
}

/// A total with a big number.
private struct MonthTotalRow: View {
    let item: MonthReview.Item

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.name).font(.subheadline.weight(.semibold))
            Text(item.value).font(.plate(.title2)).monospacedDigit()
            if let change = item.change {
                Text(change).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// A muscle or an exercise.
private struct MonthListRow: View {
    let item: MonthReview.Item

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.name).font(.headline)
            Text(item.value).font(.subheadline)
            if let change = item.change {
                Text(change).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}
