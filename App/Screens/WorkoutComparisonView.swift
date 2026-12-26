import SwiftUI
import PlatewiseKit

/// One exercise next to the previous time it was done. Numbers only, no judgement.
struct ComparisonBlock: View {
    let item: ExerciseComparison
    let unit: WeightUnit

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.name).font(.headline)
            Text(when).font(.subheadline).foregroundStyle(.secondary)
            ForEach(item.rows(unit)) { row in line(row) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
    private var when: String {
        item.beforeDate.map { "Compared with \(HistoryText.longDay($0))" } ?? "First time you logged this exercise"
    }
    private func line(_ row: ExerciseComparison.Row) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(row.label).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text(row.text).monospacedDigit()
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(row.label).foregroundStyle(.secondary)
                Text(row.text).monospacedDigit()
            }
        }
        .font(.subheadline)
    }
}

/// For the summary shown after finishing.
struct SummaryComparison: View {
    let session: Session
    @Environment(AppModel.self) private var model

    var body: some View {
        let items: [ExerciseComparison] = model.comparison(session)
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(text: "Compared With Last Time")
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(items) { item in ComparisonBlock(item: item, unit: model.unit) }
                }
                .card()
            }
        }
    }
}

/// For a past workout's list. Closed until asked, so the sets stay near the top.
struct ComparisonSection: View {
    let session: Session
    @Environment(AppModel.self) private var model
    @State private var open = false

    var body: some View {
        let items: [ExerciseComparison] = model.comparison(session)
        if !items.isEmpty {
            Section {
                DisclosureGroup(isExpanded: $open) {
                    ForEach(items) { item in ComparisonBlock(item: item, unit: model.unit) }
                } label: {
                    Text("Compared With Last Time").font(.plate(.headline)).frame(minHeight: 44)
                }
            }
        }
    }
}
