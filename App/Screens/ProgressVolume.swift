import SwiftUI
import PlatewiseKit

/// "Am I training enough?": hard sets per muscle against the target range.
struct ProgressVolumeSection: View {
    let firstWeek: Millis

    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    /// Weeks back from this one.
    @State private var back = 0
    @State private var rows: [MuscleVolume] = []

    private var week: Millis { ProgressText.addWeeks(weekStart(nowMs()), -back) }
    private var scale: Double {
        let top = rows.map { max($0.sets, $0.target.last ?? 0) }.max() ?? 1
        return max(1, top) * 1.05
    }

    var body: some View {
        Section {
            picker
            if rows.isEmpty {
                Text("Set counts per muscle will appear here.").foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verdict)
                    Text("Bars count hard sets. The outlined area is the target range.").font(.footnote).foregroundStyle(.secondary)
                }
                ForEach(rows, id: \.muscle) { row in
                    ProgressMuscleRow(volume: row, scale: scale, current: back == 0)
                }
            }
        } header: {
            ProgressHeading(text: "Am I training enough?")
        }
        .onChange(of: back, initial: true) { _, _ in compute() }
        .onChange(of: model.sessions) { _, _ in compute() }
        .onChange(of: model.profile) { _, _ in compute() }
        // A new week may have begun while the app was away: "This week" must not keep last week's sets.
        .onChange(of: scenePhase) { _, phase in if phase == .active { compute() } }
    }

    private func compute() {
        guard let profile = model.profile else { return }
        rows = Coach.weeklyVolume(sessions: model.sessions, library: model.library, profile: profile, weekStart: week)
    }
    private var verdict: String {
        let inRange = rows.filter { $0.sets >= ($0.target.first ?? 0) }.count
        let have = inRange == 1 ? "has" : "have"
        return "\(inRange) of \(plural(rows.count, "muscle")) \(have) reached the target range\(back == 0 ? " so far" : "")."
    }
    private var picker: some View {
        HStack {
            arrow("chevron.left", "Previous week", 1).disabled(week <= firstWeek)
            Spacer()
            Text(back == 0 ? "This week" : "Week of \(ProgressText.shortDay(week.date))")
                .font(.headline)
                .multilineTextAlignment(.center)
            Spacer()
            arrow("chevron.right", "Next week", -1).disabled(back == 0)
        }
        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    }
    private func arrow(_ icon: String, _ label: String, _ step: Int) -> some View {
        Button { back = max(0, back + step) } label: {
            Image(systemName: icon).font(.headline).frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
    }
}

struct ProgressMuscleRow: View {
    let volume: MuscleVolume
    /// Sets at the full width of the bar.
    let scale: Double
    let current: Bool

    @Environment(\.plateAccent) private var accent

    private var low: Double { volume.target.first ?? 0 }
    private var high: Double { volume.target.last ?? 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack { name; Spacer(); verdict }
                VStack(alignment: .leading) { name; verdict }
            }
            bar
            Text("\(numText(volume.sets)) sets, target \(numText(low)) to \(numText(high))").font(.footnote).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(volume.muscle.label)
        .accessibilityValue("\(word). \(numText(volume.sets)) sets, target \(numText(low)) to \(numText(high)).")
    }
    private var name: some View { Text(volume.muscle.label).font(.headline) }
    private var verdict: some View { Label(word, systemImage: icon).font(.subheadline.weight(.semibold)) }
    private var word: String {
        if volume.sets < low { return "\(numText(low - volume.sets)) \(current ? "to go" : "short")" }
        return volume.sets > high ? "Above range" : "In range"
    }
    private var icon: String {
        if volume.sets < low { return "minus" }
        return volume.sets > high ? "arrow.up" : "checkmark"
    }
    private var bar: some View {
        GeometryReader { geo in
            let unit = geo.size.width / CGFloat(scale)
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Theme.field)
                    .overlay { Rectangle().strokeBorder(Color.secondary, lineWidth: 1) }
                    .frame(width: max(0, CGFloat(high - low) * unit), height: 20)
                    .offset(x: CGFloat(low) * unit)
                Capsule()
                    .fill(Theme.mark(accent))
                    .frame(width: max(0, CGFloat(volume.sets) * unit), height: 10)
            }
            .frame(width: geo.size.width, height: 20, alignment: .leading)
        }
        .frame(height: 20)
    }
}
