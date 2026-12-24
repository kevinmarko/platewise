import PlatewiseKit
import SwiftUI

/// How to do one exercise, on the wrist: the drawn figure on a loop, then the steps to read.
struct HowToView: View {
    @Environment(AppModel.self) private var model
    let exerciseId: String

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text(model.name(exerciseId)).font(.headline)
                    ListenButton(id: exerciseId, lines: spoken)
                    if let template = MovementLibrary.shared.template(for: exerciseId) {
                        WatchFigure(template: template)
                    }
                    words
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .onDisappear { SpeechReader.shared.stop(exerciseId) }
    }

    private var spoken: [String] {
        HowToSpeech.lines(name: model.name(exerciseId), guide: HowToLibrary.guide(for: exerciseId),
                          template: MovementLibrary.shared.template(for: exerciseId),
                          cues: model.exercise(exerciseId)?.cues ?? [])
    }

    @ViewBuilder private var words: some View {
        if let guide = HowToLibrary.guide(for: exerciseId) {
            step("Set up", guide.setup)
            ForEach(Array(guide.steps.enumerated()), id: \.offset) { item in
                step(title(guide, item.offset), item.element)
            }
            step("Watch out for", guide.mistakes.joined(separator: ". "))
        } else {
            // An exercise you added yourself: show the cues you wrote.
            let cues = model.exercise(exerciseId)?.cues ?? []
            if cues.isEmpty {
                Text("No steps for this one. Add cues on your iPhone.").foregroundStyle(.secondary)
            } else {
                ForEach(Array(cues.enumerated()), id: \.offset) { item in Text(item.element) }
            }
        }
    }

    private func title(_ guide: HowToGuide, _ index: Int) -> String {
        if guide.isHold { return "Then" }
        return index == 0 ? "Move" : "Return"
    }

    private func step(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(text).font(.footnote)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Reads the how-to aloud, or stops. Left out with VoiceOver, which reads the screen itself and would talk over it.
private struct ListenButton: View {
    let id: String
    let lines: [String]
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        if !voiceOver && !lines.isEmpty { button }
    }
    private var button: some View {
        let reading = SpeechReader.shared.reading == id
        return Button {
            if reading { SpeechReader.shared.stop(id) } else { SpeechReader.shared.read(id, lines: lines) }
        } label: {
            Label(reading ? "Stop" : "Listen", systemImage: reading ? "stop.fill" : "speaker.wave.2.fill")
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.secondary)
    }
}

/// The same figure as on the iPhone, coloured for a black screen.
private struct WatchFigure: View {
    let template: MovementTemplate
    private let box: FigureBox
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var dimmed
    @Environment(\.plateAccent) private var accent

    init(template: MovementTemplate) {
        self.template = template
        self.box = MovementSolver.bounds(template)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 15.0, paused: reduceMotion || dimmed)) { timeline in
            canvas(MovementSolver.pose(template, phase: phase(timeline.date)))
        }
        .frame(height: 110)
        .accessibilityHidden(true)
    }

    /// With Reduce Motion, the far end of the movement.
    private func phase(_ date: Date) -> Double {
        guard !reduceMotion else { return template.cycle == true ? 0 : 0.5 }
        let period = MovementSolver.period(template) * 1.2
        return date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
    }

    private func canvas(_ pose: MovementPose) -> some View {
        let shapes = MovementSolver.shapes(template, pose)
        return Canvas { context, size in
            paint(shapes, size: size, context: context)
        }
    }

    private func color(_ role: FigureRole) -> Color {
        switch role {
        case .body: Color(white: 0.85)
        case .far: Color(white: 0.45)
        case .gap: Color.black
        case .steel: Color(white: 0.55)
        case .dark: Color(white: 0.68)
        case .plate: WatchTheme.plate(accent)
        case .plateSoft: WatchTheme.plate(accent).opacity(0.3)
        case .pad: Color(white: 0.38)
        case .floor: Color(white: 0.28)
        case .cable: Color(white: 0.6)
        case .band: WatchTheme.plate(.green)
        }
    }

    private func paint(_ shapes: [FigureShape], size: CGSize, context: GraphicsContext) {
        let scale: Double = min(Double(size.width) / max(box.width, 1), Double(size.height) / max(box.height, 1))
        let dx: Double = (Double(size.width) - box.width * scale) / 2 - box.minX * scale
        let dy: Double = (Double(size.height) - box.height * scale) / 2 - box.minY * scale
        for shape in shapes {
            let points: [CGPoint] = shape.points.map { CGPoint(x: $0.x * scale + dx, y: $0.y * scale + dy) }
            guard let first = points.first else { continue }
            let shading = GraphicsContext.Shading.color(color(shape.role))
            let measure: Double = shape.size * scale
            var path = Path()
            switch shape.kind {
            case .line:
                path.addLines(points)
                context.stroke(path, with: shading, style: StrokeStyle(lineWidth: measure, lineCap: .round, lineJoin: .round))
            case .circle:
                path.addEllipse(in: CGRect(x: Double(first.x) - measure, y: Double(first.y) - measure, width: measure * 2, height: measure * 2))
                context.fill(path, with: shading)
            case .ring:
                let radius: Double = measure + scale
                path.addEllipse(in: CGRect(x: Double(first.x) - radius, y: Double(first.y) - radius, width: radius * 2, height: radius * 2))
                context.stroke(path, with: shading, lineWidth: 2 * scale)
            case .polygon:
                path.addLines(points)
                path.closeSubpath()
                context.fill(path, with: shading)
            }
        }
    }
}
