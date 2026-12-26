import SwiftUI
import PlatewiseKit

/// The row on Progress that opens muscle recovery.
struct ProgressRecoverySection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var line = ""

    var body: some View {
        Section {
            NavigationLink {
                RecoveryView()
            } label: {
                label
            }
        }
        .onAppear { update() }
        .onChange(of: model.sessions) { _, _ in update() }
        .onChange(of: model.active) { _, _ in update() }
        // Time has passed while the app was away.
        .onChange(of: scenePhase) { _, phase in if phase == .active { update() } }
    }

    private var label: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Muscle Recovery").font(.headline)
            Text(line).font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private func update() {
        let all = model.muscleRecovery()
        let none = all.allSatisfy { $0.lastTrained == nil }
        line = none ? "See which muscles are ready once you log a set." : Recovery.readyLine(all)
    }
}

/// "What can I train today?": an estimate per muscle from the sets logged.
struct RecoveryView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    @State private var all: [MuscleRecovery] = []
    @State private var now: Millis = nowMs()

    private var hasHistory: Bool { all.contains { $0.lastTrained != nil } }

    var body: some View {
        List {
            if hasHistory {
                Group {
                    summary
                    rows("Recovering", Recovery.recovering(all))
                    rows("Ready", Recovery.rested(all))
                    untrained
                    method
                }
                .listRowBackground(Theme.card)
            }
        }
        .appScreen()
        .listStyle(.insetGrouped)
        .overlay { if !hasHistory { empty } }
        .navigationTitle("Muscle Recovery")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { update() }
        .onChange(of: model.sessions) { _, _ in update() }
        .onChange(of: model.active) { _, _ in update() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { update() } }
    }

    private func update() {
        now = nowMs()
        all = model.muscleRecovery(now: now)
    }

    private var empty: some View {
        ContentUnavailableView {
            Label("Nothing to Estimate Yet", systemImage: "figure.strengthtraining.traditional")
        } description: {
            Text("Log a set in a workout and you will see which muscles are still recovering. Warm-up sets do not count.")
        } actions: {
            Button("Go to Today") { router.tab = .today }.buttonStyle(.primary)
        }
    }

    private var summary: some View {
        Section {
            Text(Recovery.readyLine(all)).font(.headline)
            map
            Text("This is an estimate from the sets you logged, not a measurement of your body.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var map: some View {
        let long = muscles(.recovering)
        let soon = muscles(.soon)
        return MuscleMapView(primary: long, secondary: soon,
                             caption: "Front and back. Solid: more than a day to go. Striped: ready within a day. Plain: ready.",
                             description: spoken(long, soon))
    }
    private func muscles(_ state: MuscleRecovery.State) -> [Muscle] { all.filter { $0.state == state }.map(\.muscle) }
    private func spoken(_ long: [Muscle], _ soon: [Muscle]) -> String {
        if long.isEmpty && soon.isEmpty { return "Muscle map. Every muscle is ready." }
        var text = "Muscle map."
        if !long.isEmpty { text += " More than a day to go: \(long.map(\.label).joined(separator: ", "))." }
        if !soon.isEmpty { text += " Ready within a day: \(soon.map(\.label).joined(separator: ", "))." }
        return text + " The rest are ready."
    }

    @ViewBuilder private func rows(_ title: String, _ list: [MuscleRecovery]) -> some View {
        if !list.isEmpty {
            Section {
                ForEach(list) { item in RecoveryRow(item: item, history: item.history(now: now)) }
            } header: {
                ProgressHeading(text: title)
            }
        }
    }

    @ViewBuilder private var untrained: some View {
        let list = Recovery.untrained(all)
        if !list.isEmpty {
            Section {
                Text(list.map(\.muscle.label).joined(separator: ", "))
            } header: {
                ProgressHeading(text: "Not Trained Yet")
            }
        }
    }

    private var method: some View {
        Section {
            Text("Each hard set adds 8 hours before a muscle counts as ready. A set where the muscle only helps adds 4. Sets add up, to 4 days at most. Warm-up sets do not count.")
            Text("Sleep, food, how heavy you went and how you feel are not counted, so go by how you feel too.")
        } header: {
            ProgressHeading(text: "How This Is Worked Out")
        }
    }
}

private struct RecoveryRow: View {
    let item: MuscleRecovery
    let history: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // At the largest sizes the two cannot share a line without words breaking apart.
            if typeSize.isAccessibilitySize {
                name
                status
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack { name; Spacer(); status }
                    VStack(alignment: .leading) { name; status }
                }
            }
            Text(history).font(.footnote).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.muscle.label)
        .accessibilityValue("\(item.status). \(history).")
    }
    private var name: some View { Text(item.muscle.label).font(.headline) }
    private var status: some View { Label(item.status, systemImage: icon).font(.subheadline.weight(.semibold)) }
    private var icon: String {
        switch item.state {
        case .ready: "checkmark"
        case .soon: "hourglass.bottomhalf.filled"
        case .recovering: "clock"
        }
    }
}
