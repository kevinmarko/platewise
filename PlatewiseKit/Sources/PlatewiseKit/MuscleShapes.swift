import Foundation

// Front and back body drawings for the muscle map. Frame 100 x 206, centre line x = 50.
// Each list is the right-hand half as (distance from centre, y); the other half is mirrored.

public struct MuscleRegion: Sendable {
    public let muscle: Muscle
    /// One closed polygon per side.
    public let polygons: [[FigurePoint]]
}

public enum MuscleDrawing {
    public static let width = 100.0
    public static let height = 206.0

    private static let halfOutline: [(Double, Double)] = [
        (0, 25), (5, 25), (6, 32), (14, 36), (23, 39), (28.5, 46), (30, 60), (33, 79), (37, 94), (39.5, 108), (43, 117), (40, 123), (35.5, 119), (33, 108),
        (27.5, 91), (23, 78), (19.5, 57), (15, 68), (14, 81), (18, 97), (19.5, 118), (15, 140), (13.5, 147), (15.5, 162), (10, 191), (14, 201), (3, 201),
        (3.5, 191), (2.5, 164), (3.5, 146), (1.5, 122), (0, 107),
    ]
    private static let traps: [(Double, Double)] = [(5, 28), (7, 33), (14, 37), (9, 38), (4, 37)]
    private static let forearm: [(Double, Double)] = [(25, 81), (31, 80), (35, 93), (37.5, 107), (34, 107), (28.5, 93)]
    private static let front: [(Muscle, [(Double, Double)])] = [
        (.traps, traps),
        (.shoulders, [(16, 38), (23, 40), (27.5, 46), (28.5, 56), (23, 53), (19.5, 45)]),
        (.chest, [(1, 40), (12, 39.5), (18, 46), (18.5, 55), (12, 60), (1, 58)]),
        (.biceps, [(21.5, 55), (27.5, 57), (30, 68), (30.5, 76), (25, 76), (21, 63)]),
        (.forearms, forearm),
        (.core, [(1, 62), (10.5, 63), (11.5, 76), (10, 91), (1, 100)]),
        (.adductors, [(2, 108), (7, 104), (6, 120), (4, 133), (2, 121)]),
        (.quads, [(10, 101), (17, 102), (18, 119), (13.5, 141), (7, 142), (6.5, 126)]),
        (.calves, [(5, 151), (10, 150), (14, 162), (10.5, 181), (6, 181), (4, 165)]),
    ]
    private static let back: [(Muscle, [(Double, Double)])] = [
        (.traps, [(1, 27), (5, 28), (7, 33), (15, 38), (8, 43), (1, 60)]),
        (.shoulders, [(17, 39), (23.5, 40), (27.5, 46), (28, 54), (22, 51)]),
        (.back, [(9, 45), (17, 45), (18.5, 54), (10, 60), (4, 58)]),
        (.lats, [(3, 64), (11, 62), (18, 57), (16, 68), (12.5, 80), (4, 78)]),
        (.lowerBack, [(1, 80), (11, 83), (12.5, 93), (1, 95)]),
        (.triceps, [(21, 54), (27.5, 56), (30, 68), (30.5, 77), (25, 76), (20.5, 62)]),
        (.forearms, forearm),
        (.glutes, [(1, 98), (10, 96), (17, 101), (17.5, 112), (10, 118), (2, 114)]),
        (.hamstrings, [(3, 121), (10, 121), (16.5, 119), (14.5, 134), (12, 145), (5, 145), (3, 132)]),
        (.calves, [(5, 150), (10, 149), (14.5, 161), (11, 178), (8, 172), (4.5, 177), (3.5, 162)]),
    ]

    /// Closed Catmull-Rom through the points, flattened.
    private static func smooth(_ p: [FigurePoint]) -> [FigurePoint] {
        var out: [FigurePoint] = []
        let n = p.count
        for i in 0..<n {
            let a = p[(i + n - 1) % n], b = p[i], c = p[(i + 1) % n], d = p[(i + 2) % n]
            let c1 = b + (c - a) * (1.0 / 8), c2 = c - (d - b) * (1.0 / 8)
            for s in 0..<6 {
                let t = Double(s) / 6, u = 1 - t
                out.append(b * (u * u * u) + c1 * (3 * u * u * t) + c2 * (3 * u * t * t) + c * (t * t * t))
            }
        }
        return out
    }
    private static func side(_ half: [(Double, Double)], _ sign: Double) -> [FigurePoint] {
        smooth(half.map { FigurePoint(50 + sign * $0.0, $0.1) })
    }

    /// Body outline, then the head.
    public static let silhouette: [[FigurePoint]] = {
        let right = halfOutline.map { FigurePoint(50 + $0.0, $0.1) }
        let left = halfOutline.dropFirst().dropLast().reversed().map { FigurePoint(50 - $0.0, $0.1) }
        let head = (0..<24).map { i -> FigurePoint in
            let a = Double(i) / 24 * 2 * Double.pi
            return FigurePoint(50 + 8.5 * cos(a), 15 + 11 * sin(a))
        }
        return [smooth(right + left), head]
    }()

    public static func regions(isFront: Bool) -> [MuscleRegion] {
        (isFront ? front : back).map { MuscleRegion(muscle: $0.0, polygons: [side($0.1, 1), side($0.1, -1)]) }
    }
}
