import SwiftUI
import PlatewiseKit

/// The picture of a finished workout: the app's charcoal cards, the same in light and dark, with fixed colours and type sizes.
struct WorkoutShareCardView: View {
    let card: WorkoutShareCard
    let accent: Accent

    private let grey = Color.white.opacity(0.65)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            top
            picture(stats)
            if !card.records.isEmpty { picture(records) }
            if !card.exercises.isEmpty { picture(exercises) }
            Text("Platewise").font(heavy(13)).foregroundStyle(grey)
        }
        .padding(16)
        .foregroundStyle(Color.white)
        .frame(width: 390, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background(Theme.pictureBackground)
        .environment(\.colorScheme, .dark)
    }

    private func picture(_ content: some View) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.pictureCard, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
    }

    private func heavy(_ size: CGFloat) -> Font { .system(size: size, weight: .bold) }
    private var day: String { card.startedAt.date.formatted(date: .complete, time: .omitted) }

    private var top: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(card.name).font(heavy(26))
            Text(day).font(.system(size: 15))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .foregroundStyle(Theme.onAccent(accent))
        .background(Theme.plate(accent), in: RoundedRectangle(cornerRadius: Theme.cardRadius))
    }

    private var stats: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                stat("Duration", card.duration)
                stat("Sets", "\(card.sets)")
            }
            // A row of its own: time and distance are too long to share one.
            if let cardio = card.cardio { stat("Cardio", cardio) }
            HStack(alignment: .top, spacing: 12) {
                if let total = card.totalWeight { stat("Total weight", total) }
                if card.recordCount > 0 { stat("Records set", "\(card.recordCount)") }
            }
        }
    }
    private func stat(_ name: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.system(size: 14)).foregroundStyle(grey)
            Text(value).font(heavy(22)).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var records: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Records").font(heavy(16))
            ForEach(card.records.indices, id: \.self) { i in Text(card.records[i]).font(.system(size: 15)) }
            if card.moreRecords > 0 { more(card.moreRecords) }
        }
    }
    private var exercises: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Top Sets").font(heavy(16))
            ForEach(card.exercises.indices, id: \.self) { i in row(card.exercises[i]) }
            if card.moreExercises > 0 { more(card.moreExercises) }
        }
    }
    private func row(_ set: WorkoutShareCard.TopSet) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(set.name).font(.system(size: 16, weight: .semibold))
            Text(set.text).font(.system(size: 15)).monospacedDigit().foregroundStyle(grey)
        }
    }
    private func more(_ count: Int) -> some View {
        Text("and \(count) more").font(.system(size: 15)).foregroundStyle(grey)
    }
}

/// Shows the picture before anything leaves the phone.
struct WorkoutShareSheet: View {
    let session: Session

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.plateAccent) private var accent
    @State private var picture: Image?
    @State private var spoken = ""
    @State private var failed = false

    var body: some View {
        NavigationStack {
            ScrollView { preview.padding(16) }
                .appScreen()
                .safeAreaInset(edge: .bottom) { share }
                .navigationTitle("Share Workout")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                }
                .task { render() }
        }
    }

    @ViewBuilder private var preview: some View {
        if let picture {
            picture
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 390)
                .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
                .overlay { RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(Color.secondary.opacity(0.4), lineWidth: 1) }
                .frame(maxWidth: .infinity)
                .accessibilityLabel(spoken)
        } else if failed {
            Text("Could not make the picture. Close this and try again.").card()
        } else {
            ProgressView()
        }
    }

    @ViewBuilder private var share: some View {
        if let picture {
            ShareLink(item: picture, preview: SharePreview(session.name, image: picture)) {
                Label("Share Picture", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(.primary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Theme.background)
        }
    }

    @MainActor private func render() {
        let card = model.shareCard(session)
        spoken = card.spoken(day: card.startedAt.date.formatted(date: .complete, time: .omitted))
        let renderer = ImageRenderer(content: WorkoutShareCardView(card: card, accent: accent))
        renderer.scale = 3
        renderer.isOpaque = true
        if let image = renderer.uiImage { picture = Image(uiImage: image) } else { failed = true }
    }
}
