import SwiftUI
import PlatewiseKit

struct WorkoutFinishSheet: View {
    let onFinish: (Int?, String) -> Void
    let onDiscard: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var fatigue: Int?
    @State private var note: String = ""
    @State private var confirm: Bool = false

    var body: some View {
        let done: Int = model.loggedSets
        NavigationStack {
            Form {
                Group {
                    if done > 0 { details } else {
                        Text("You can keep going or discard this workout.")
                    }
                    Section {
                        Button("Keep Going") { dismiss() }.frame(minHeight: 44)
                        Button("Discard Workout", role: .destructive) { confirm = true }.frame(minHeight: 44)
                    }
                }
                .listRowBackground(Theme.card)
            }
            .appScreen()
            .navigationTitle(done > 0 ? "Finish Workout" : "Nothing Logged Yet")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                if done > 0 {
                    Button("Finish") { onFinish(fatigue, note) }
                        .buttonStyle(.primary)
                        .accessibilityIdentifier("confirmFinish")
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Theme.background)
                }
            }
            .confirmationDialog("Discard workout?", isPresented: $confirm, titleVisibility: .visible) {
                Button("Discard Workout", role: .destructive, action: onDiscard)
            } message: {
                Text(done > 0 ? "This deletes \(plural(done, "logged set")) for good." : "This workout will be deleted.")
            }
        }
    }

    @ViewBuilder private var details: some View {
        if model.unloggedSets > 0 {
            Text("\(plural(model.unloggedSets, "set")) not logged will be dropped.")
        }
        Section("How worn out are you? (optional)") {
            ForEach(1...5, id: \.self) { n in choice(n) }
        }
        Section("Note (optional)") {
            TextField("How did it go?", text: $note, axis: .vertical).lineLimit(2...6)
        }
    }

    private func choice(_ n: Int) -> some View {
        Button { fatigue = fatigue == n ? nil : n } label: {
            HStack(spacing: 12) {
                Text("\(n)").font(.plate(.headline))
                Text(HistoryText.fatigue[n - 1])
                Spacer(minLength: 0)
                if fatigue == n { Image(systemName: "checkmark") }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(fatigue == n ? .isSelected : [])
    }
}

struct WorkoutSummaryView: View {
    let session: Session
    let onDone: () -> Void
    @Environment(AppModel.self) private var model
    @State private var sharing = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                band
                Button("Share This Workout", systemImage: "square.and.arrow.up") { sharing = true }
                    .buttonStyle(.secondary)
                CoolDownButton(session: session)
                notes
                SummaryComparison(session: session)
            }
            .padding(16)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Done", action: onDone)
                .buttonStyle(.primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Theme.background)
        }
        .background(Theme.background)
        .sheet(isPresented: $sharing) { WorkoutShareSheet(session: session) }
    }

    private var band: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Workout Saved").font(.plate(.largeTitle)).accessibilityAddTraits(.isHeader)
                Text(session.name).font(.headline)
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 24) { stats }
                VStack(alignment: .leading, spacing: 12) { stats }
            }
        }
        .card()
    }

    @ViewBuilder private var stats: some View {
        let totals = model.totals(session)
        let seconds: Double = ((session.endedAt ?? session.startedAt) - session.startedAt) / 1000
        stat("Duration", clockText(seconds))
        stat("Sets", "\(totals.sets)")
        let cardio = model.cardioTotals(session)
        if let cardio { stat("Cardio", Cardio.totalsText(cardio, model.unit)) }
        // A run moves no weight, and "0 lb" would read like a failure.
        if cardio == nil || totals.volumeKg > 0 { stat("Total weight", "\(Int(fromKg(totals.volumeKg, model.unit).rounded()).formatted()) \(model.unit.rawValue)") }
    }
    private func stat(_ name: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.subheadline).foregroundStyle(.secondary)
            Text(value).font(.plate(.title2)).monospacedDigit().fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var notes: some View {
        let list: [ReviewNote] = session.review ?? []
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 16) {
                SectionTitle(text: "What to Know")
                ForEach(list.indices, id: \.self) { i in note(list[i]) }
            }
            .card()
        }
    }
    private func note(_ n: ReviewNote) -> some View {
        let icon: String
        let color: Color
        switch n.kind {
        case .win: icon = "checkmark.circle.fill"; color = .green
        case .next: icon = "arrow.right.circle.fill"; color = .blue
        case .watch: icon = "exclamationmark.triangle.fill"; color = .orange
        case .refer: icon = "cross.circle.fill"; color = .red
        }
        return Label { Text(HistoryText.inUnit(n.text, model.unit)) } icon: { Image(systemName: icon).foregroundStyle(color) }
    }
}
