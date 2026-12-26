import SwiftUI
import PlatewiseKit

// Drawn exercise art. Shapes come from PlatewiseKit (MovementSolver, MuscleDrawing); this file only paints them.

private struct ArtColors {
    let dark: Bool
    let accent: Accent
    let gap: Color

    private func grey(_ light: (Double, Double, Double), _ night: (Double, Double, Double)) -> Color {
        let c = dark ? night : light
        return Color(red: c.0 / 255, green: c.1 / 255, blue: c.2 / 255)
    }
    func color(_ role: FigureRole) -> Color {
        switch role {
        case .body: grey((70, 76, 90), (208, 212, 222))
        case .far: grey((160, 166, 178), (110, 115, 128))
        case .gap: gap
        case .steel: Theme.steel
        case .dark: grey((70, 70, 80), (170, 170, 182))
        case .plate: Theme.mark(accent)
        case .plateSoft: Theme.mark(accent).opacity(0.25)
        case .pad: grey((48, 48, 56), (95, 95, 108))
        case .floor: grey((205, 205, 212), (70, 70, 76))
        case .cable: grey((110, 110, 120), (150, 150, 162))
        case .band: Theme.plate(.green)
        }
    }
    var bodyBase: Color { grey((222, 223, 228), (58, 59, 66)) }
    var restingMuscle: Color { grey((197, 199, 207), (84, 86, 96)) }
}

private func polygon(_ points: [CGPoint]) -> Path {
    var path = Path()
    path.addLines(points)
    path.closeSubpath()
    return path
}

private func paint(_ shapes: [FigureShape], in box: FigureBox, size: CGSize, context: GraphicsContext, colors: ArtColors) {
    let scale: Double = min(Double(size.width) / max(box.width, 1), Double(size.height) / max(box.height, 1))
    let dx: Double = (Double(size.width) - box.width * scale) / 2 - box.minX * scale
    let dy: Double = (Double(size.height) - box.height * scale) / 2 - box.minY * scale
    for shape in shapes {
        let points: [CGPoint] = shape.points.map { CGPoint(x: $0.x * scale + dx, y: $0.y * scale + dy) }
        guard let first = points.first else { continue }
        let shading = GraphicsContext.Shading.color(colors.color(shape.role))
        let measure: Double = shape.size * scale
        switch shape.kind {
        case .line:
            var path = Path()
            path.addLines(points)
            context.stroke(path, with: shading, style: StrokeStyle(lineWidth: measure, lineCap: .round, lineJoin: .round))
        case .circle:
            let rect = CGRect(x: Double(first.x) - measure, y: Double(first.y) - measure, width: measure * 2, height: measure * 2)
            context.fill(Path(ellipseIn: rect), with: shading)
        case .ring:
            let radius: Double = measure + scale
            let rect = CGRect(x: Double(first.x) - radius, y: Double(first.y) - radius, width: radius * 2, height: radius * 2)
            context.stroke(Path(ellipseIn: rect), with: shading, lineWidth: 2 * scale)
        case .polygon:
            context.fill(polygon(points), with: shading)
        }
    }
}

/// One still pose.
struct FigureCanvas: View {
    let template: MovementTemplate
    let pose: MovementPose
    let box: FigureBox
    var gap: Color = Theme.card
    @Environment(\.colorScheme) private var scheme
    @Environment(\.plateAccent) private var accent

    var body: some View {
        let colors = ArtColors(dark: scheme == .dark, accent: accent, gap: gap)
        let shapes = MovementSolver.shapes(template, pose)
        Canvas { context, size in
            paint(shapes, in: box, size: size, context: context, colors: colors)
        }
    }
}

/// The exercise drawn as a looping figure. Draws nothing when there is no drawing for it.
struct MovementView: View {
    let exerciseId: String
    var height: CGFloat = 210

    static func hasDrawing(_ exerciseId: String) -> Bool { MovementLibrary.shared.template(for: exerciseId) != nil }

    var body: some View {
        if let template = MovementLibrary.shared.template(for: exerciseId) {
            MovementLoop(exerciseId: exerciseId, template: template, box: MovementSolver.bounds(template), height: height)
                .id(exerciseId)
        }
    }
}

private struct MovementLoop: View {
    let exerciseId: String
    let template: MovementTemplate
    let box: FigureBox
    let height: CGFloat
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false

    var body: some View {
        Group {
            if reduceMotion { still } else { moving }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(.isImage)
    }

    private var spoken: String {
        let name = model.exercise(exerciseId)?.name ?? "this exercise"
        return reduceMotion ? "Drawing of the start and end of \(name)" : "Moving drawing of \(name)"
    }

    private var still: some View {
        let poses = MovementSolver.stillPoses(template)
        return HStack(spacing: 12) {
            ForEach(Array(poses.enumerated()), id: \.offset) { item in
                FigureCanvas(template: template, pose: item.element, box: box)
            }
        }
    }

    private var moving: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !visible)) { timeline in
            frame(at: timeline.date)
        }
        .onAppear { visible = true }
        .onDisappear { visible = false }
    }

    private func frame(at date: Date) -> FigureCanvas {
        let period = MovementSolver.period(template)
        let phase = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
        return FigureCanvas(template: template, pose: MovementSolver.pose(template, phase: phase), box: box)
    }
}

/// Small still figure for list rows: the end position. Keeps its space when there is no drawing.
struct MovementThumbnail: View {
    let exerciseId: String
    var width: CGFloat = 56

    var body: some View {
        Group {
            if let template = MovementLibrary.shared.template(for: exerciseId), let pose = MovementSolver.stillPoses(template).last {
                FigureCanvas(template: template, pose: pose, box: box(template, pose), gap: Theme.card)
            } else {
                Color.clear
            }
        }
        .frame(width: width, height: width * 52 / 56)
        .accessibilityHidden(true)
    }

    private func box(_ template: MovementTemplate, _ pose: MovementPose) -> FigureBox {
        var out = FigureBox(minX: 160, minY: 130, maxX: 0, maxY: 0)
        for shape in MovementSolver.shapes(template, pose) where shape.role != .floor {
            for p in shape.points {
                out.minX = min(out.minX, p.x - 6); out.maxX = max(out.maxX, p.x + 6)
                out.minY = min(out.minY, p.y - 6); out.maxY = max(out.maxY, p.y + 6)
            }
        }
        return out
    }
}

// MARK: Muscle map

/// Front and back of the body. Main muscles are filled; the others worked are striped and outlined.
struct MuscleMapView: View {
    let primary: [Muscle]
    let secondary: [Muscle]
    /// Words for another meaning of solid and striped.
    var caption: String?
    var description: String?

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 24) {
                BodyCanvas(isFront: true, primary: primary, secondary: secondary)
                BodyCanvas(isFront: false, primary: primary, secondary: secondary)
            }
            .frame(height: 220)
            Text(caption ?? (secondary.isEmpty ? "Front and back. Solid: main muscles." : "Front and back. Solid: main muscles. Striped: also works."))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(description ?? spoken)
        .accessibilityAddTraits(.isImage)
    }

    private var spoken: String {
        let main = "Muscle map. Main muscles: \(primary.map(\.label).joined(separator: ", "))."
        return secondary.isEmpty ? main : "\(main) Also works: \(secondary.map(\.label).joined(separator: ", "))."
    }
}

private struct BodyCanvas: View {
    let isFront: Bool
    let primary: [Muscle]
    let secondary: [Muscle]
    @Environment(\.colorScheme) private var scheme
    @Environment(\.plateAccent) private var accent

    var body: some View {
        let colors = ArtColors(dark: scheme == .dark, accent: accent, gap: Theme.card)
        Canvas { context, size in
            draw(context, size, colors)
        }
        .aspectRatio(CGFloat(MuscleDrawing.width / MuscleDrawing.height), contentMode: .fit)
    }

    private func draw(_ context: GraphicsContext, _ size: CGSize, _ colors: ArtColors) {
        let scale: Double = min(Double(size.width) / MuscleDrawing.width, Double(size.height) / MuscleDrawing.height)
        func path(_ points: [FigurePoint]) -> Path {
            polygon(points.map { CGPoint(x: $0.x * scale, y: $0.y * scale) })
        }
        for part in MuscleDrawing.silhouette {
            context.fill(path(part), with: .color(colors.bodyBase))
        }
        let strong = Theme.mark(accent)
        for region in MuscleDrawing.regions(isFront: isFront) {
            for points in region.polygons {
                let shape = path(points)
                if primary.contains(region.muscle) {
                    context.fill(shape, with: .color(strong))
                } else if secondary.contains(region.muscle) {
                    stripes(context, shape, scale: scale, color: strong)
                } else {
                    context.fill(shape, with: .color(colors.restingMuscle))
                }
            }
        }
    }

    private func stripes(_ context: GraphicsContext, _ shape: Path, scale: Double, color: Color) {
        context.fill(shape, with: .color(color.opacity(0.28)))
        var clipped = context
        clipped.clip(to: shape)
        let width: Double = MuscleDrawing.width * scale
        let height: Double = MuscleDrawing.height * scale
        var lines = Path()
        var x: Double = -height
        while x < width {
            lines.move(to: CGPoint(x: x, y: height))
            lines.addLine(to: CGPoint(x: x + height, y: 0))
            x += 3.2 * scale
        }
        clipped.stroke(lines, with: .color(color), lineWidth: 0.9 * scale)
        context.stroke(shape, with: .color(color), lineWidth: 0.8 * scale)
    }
}
