import SwiftUI
import PlatewiseKit

/// How far the walkthrough has got. A value, so the player and the step list below it share one.
struct HowToClock: Equatable {
    /// Seconds into the walkthrough at the last play, pause or jump.
    private var held: Double = 0
    /// Set while playing.
    private var since: Date?
    private var started: Bool = false

    var playing: Bool { since != nil }

    func time(at date: Date) -> Double { held + (since.map { date.timeIntervalSince($0) } ?? 0) }

    /// Plays the first time the player appears, and never again, so a pause stays a pause.
    mutating func autoplay() {
        guard !started else { return }
        play()
    }
    mutating func play() {
        started = true
        if since == nil { since = Date() }
    }
    mutating func pause() {
        held = time(at: Date())
        since = nil
    }
    mutating func seek(to seconds: Double) {
        held = seconds
        if since != nil { since = Date() }
    }
    /// Jumps to a chapter. Paused, it lands where the movement ends, so the still picture shows the result.
    mutating func show(_ chapter: Int, of walkthrough: HowToWalkthrough) {
        guard walkthrough.chapters.indices.contains(chapter) else { return }
        let motion = playing ? 0 : walkthrough.chapters[chapter].motion
        seek(to: walkthrough.start(of: chapter) + motion)
    }
}

/// The drawn figure acting out one exercise, a captioned step at a time, with play and step buttons.
struct HowToPlayer: View {
    let exerciseId: String
    let walkthrough: HowToWalkthrough
    let template: MovementTemplate
    @Binding var clock: HowToClock

    private let box: FigureBox
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.plateAccent) private var accent
    @State private var visible = false

    init(exerciseId: String, walkthrough: HowToWalkthrough, template: MovementTemplate, clock: Binding<HowToClock>) {
        self.exerciseId = exerciseId
        self.walkthrough = walkthrough
        self.template = template
        self._clock = clock
        self.box = MovementSolver.bounds(template)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !visible || !clock.playing)) { timeline in
            screen(at: clock.time(at: timeline.date))
        }
        .onAppear {
            visible = true
            if !reduceMotion { clock.autoplay() }
        }
        .onDisappear { visible = false }
    }

    private func screen(at time: Double) -> some View {
        let spot = walkthrough.position(at: time)
        let chapter = walkthrough.chapters[spot.chapter]
        // With Reduce Motion the figure holds the pose each step ends on.
        let phase: Double = reduceMotion ? chapter.to : chapter.phase(after: spot.elapsed)
        return VStack(spacing: 10) {
            figure(phase)
            progress(spot.chapter, elapsed: spot.elapsed)
            captions(spot.chapter)
            controls(spot.chapter)
        }
    }

    private func figure(_ phase: Double) -> some View {
        FigureCanvas(template: template, pose: MovementSolver.pose(template, phase: phase), box: box)
            .frame(maxWidth: .infinity)
            .frame(height: 220)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Drawing of \(model.exercise(exerciseId)?.name ?? "this exercise")")
            .accessibilityAddTraits(.isImage)
    }

    private func progress(_ current: Int, elapsed: Double) -> some View {
        HStack(spacing: 4) {
            ForEach(walkthrough.chapters) { chapter in
                ProgressView(value: fill(chapter, current: current, elapsed: elapsed))
                    .tint(Theme.plate(accent))
            }
        }
        .accessibilityHidden(true)
    }

    private func fill(_ chapter: HowToChapter, current: Int, elapsed: Double) -> Double {
        if chapter.id < current { return 1 }
        if chapter.id > current { return 0 }
        return min(1, max(0, elapsed / chapter.seconds))
    }

    /// Every caption is laid out and only one shown, so the page does not jump as they change.
    private func captions(_ current: Int) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(walkthrough.chapters) { chapter in
                caption(chapter)
                    .opacity(chapter.id == current ? 1 : 0)
                    .accessibilityHidden(chapter.id != current)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func caption(_ chapter: HowToChapter) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(chapter.id + 1) of \(walkthrough.chapters.count): \(chapter.title)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(chapter.text)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func controls(_ current: Int) -> some View {
        let count: Int = walkthrough.chapters.count
        return HStack(spacing: 32) {
            control("backward.end.fill", "Previous step") { clock.show((current + count - 1) % count, of: walkthrough) }
            control(clock.playing ? "pause.fill" : "play.fill", clock.playing ? "Pause" : "Play") {
                if clock.playing { clock.pause() } else { clock.play() }
            }
            control("forward.end.fill", "Next step") { clock.show((current + 1) % count, of: walkthrough) }
        }
        .frame(maxWidth: .infinity)
    }

    private func control(_ icon: String, _ name: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title2)
                .frame(width: 48, height: 44)
                .contentShape(Rectangle())
        }
        // Without this a tap anywhere in the list row would press all three.
        .buttonStyle(.borderless)
        .accessibilityLabel(name)
    }
}
