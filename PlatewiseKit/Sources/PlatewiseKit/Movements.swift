import Foundation

// Drawn movement figures. Data lives in Resources/movements.json; this file solves poses and
// turns them into plain shapes, so the app and the tests (and the preview tool) share one drawing.
// Units: x to the right, y down, frame 160 x 130. Side view faces right.
// Angles are degrees, 0 = up, clockwise positive.

public struct FigurePoint: Codable, Hashable, Sendable {
    public var x: Double
    public var y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        x = try c.decode(Double.self); y = try c.decode(Double.self)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.unkeyedContainer()
        try c.encode(x); try c.encode(y)
    }
    static func + (l: FigurePoint, r: FigurePoint) -> FigurePoint { FigurePoint(l.x + r.x, l.y + r.y) }
    static func - (l: FigurePoint, r: FigurePoint) -> FigurePoint { FigurePoint(l.x - r.x, l.y - r.y) }
    static func * (l: FigurePoint, s: Double) -> FigurePoint { FigurePoint(l.x * s, l.y * s) }
    static func direction(_ degrees: Double) -> FigurePoint {
        let a = degrees * .pi / 180
        return FigurePoint(sin(a), -cos(a))
    }
    public var length: Double { (x * x + y * y).squareRoot() }
    static func mix(_ a: FigurePoint, _ b: FigurePoint, _ t: Double) -> FigurePoint { a + (b - a) * t }
}

public enum FigureBone {
    public static let halfTorso = 15.0
    public static let upperArm = 17.0
    public static let forearm = 17.0
    public static let thigh = 26.0
    public static let shin = 25.0
    public static let foot = 10.0
    public static let neck = 11.0
    public static let headRadius = 6.5
}

/// One key pose. Anything left out is taken from the first pose of the movement.
public struct MovementPose: Codable, Hashable, Sendable {
    /// Exactly one of these places the body: the hips, the shoulders, the upper back (a back squat bar) or the front of the shoulders (rack).
    public var hip: FigurePoint?
    public var sh: FigurePoint?
    public var trap: FigurePoint?
    public var rack: FigurePoint?
    public var torso: Double?
    /// Extra bend of the upper spine. Zero means a neutral, straight back.
    public var curl: Double?
    public var head: Double?
    public var shrug: Double?
    /// Hand and ankle targets (solved with two-bone IK)...
    public var hN: FigurePoint?
    public var hF: FigurePoint?
    public var fN: FigurePoint?
    public var fF: FigurePoint?
    /// ...or upper and lower segment angles.
    public var aN: [Double]?
    public var aF: [Double]?
    public var lN: [Double]?
    public var lF: [Double]?
    /// Foot direction, ankle to toe.
    public var ftN: Double?
    public var ftF: Double?
}

/// Which way elbows and knees bend: +1 or -1.
public struct MovementBend: Codable, Hashable, Sendable {
    public var aN: Double?
    public var aF: Double?
    public var lN: Double?
    public var lF: Double?
}

/// A place a prop hangs on: a joint name (with an offset) or a fixed point.
public struct PropRef: Codable, Hashable, Sendable {
    public var j: String?
    public var p: FigurePoint?
    public var d: FigurePoint?
}

public struct MovementProp: Codable, Hashable, Sendable {
    /// line, dot, poly, plate, barbell (front view), dumbbell, dumbbellEnd, kettlebell, cable, band, stack
    public var k: String
    public var a: PropRef?
    public var b: PropRef?
    public var pts: [PropRef]?
    public var w: Double?
    public var r: Double?
    /// Degrees; nil on a held weight means square to the forearm.
    public var ang: Double?
    public var role: FigureRole?
    /// 0 behind the body, 1 between the far limbs and the torso, 2 in front.
    public var z: Int?
}

public struct MovementTemplate: Codable, Hashable, Sendable {
    public var view: String
    /// Seconds from one key pose to the next.
    public var dur: Double
    /// True: poses run in order and wrap round. False: there and back.
    public var cycle: Bool?
    public var bend: MovementBend?
    public var floor: Bool?
    /// For a body held rigid (push-up, plank): the hips stay `radius` from this point (the ankles or knees),
    /// so the figure swings round it and the legs do not fold between key poses.
    public var pivot: FigurePoint?
    public var radius: Double?
    public var poses: [MovementPose]
    public var props: [MovementProp]?
    public var isFront: Bool { view == "front" }
}

public struct FigureLimb: Hashable, Sendable {
    public var root: FigurePoint
    public var joint: FigurePoint
    public var end: FigurePoint
    /// False when the hand or foot could not get to its target.
    public var reached: Bool = true
}

public struct FigureSkeleton: Hashable, Sendable {
    public var hip: FigurePoint
    public var mid: FigurePoint
    public var shoulder: FigurePoint
    public var head: FigurePoint
    public var armN: FigureLimb
    public var armF: FigureLimb
    public var legN: FigureLimb
    public var legF: FigureLimb
    public var toeN: FigurePoint
    public var toeF: FigurePoint
    public var torso: Double
    public var joints: [FigurePoint] {
        [hip, mid, shoulder, head, toeN, toeF] + [armN, armF, legN, legF].flatMap { [$0.root, $0.joint, $0.end] }
    }
}

public enum FigureRole: String, Codable, Sendable {
    case body, far, gap, steel, dark, plate, plateSoft, pad, floor, cable, band
}

public struct FigureShape: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable { case line, circle, polygon, ring }
    public var kind: Kind
    public var points: [FigurePoint]
    /// Line or ring width, or circle radius.
    public var size: Double
    public var role: FigureRole
}

public struct FigureBox: Hashable, Sendable {
    public var minX: Double, minY: Double, maxX: Double, maxY: Double
    public init(minX: Double, minY: Double, maxX: Double, maxY: Double) { self.minX = minX; self.minY = minY; self.maxX = maxX; self.maxY = maxY }
    public var width: Double { maxX - minX }
    public var height: Double { maxY - minY }
}

public enum MovementSolver {
    /// Two-bone IK. Lengths are kept exactly; a target out of reach leaves a straight limb pointing at it.
    static func reach(_ root: FigurePoint, _ target: FigurePoint, _ l1: Double, _ l2: Double, _ bend: Double) -> FigureLimb {
        let v = target - root
        let raw = v.length
        let d = min(l1 + l2 - 0.0001, max(abs(l1 - l2) + 0.0001, raw))
        let base = raw > 0.0001 ? atan2(v.y, v.x) : Double.pi / 2
        let cosine = max(-1, min(1, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)))
        let a = base + bend * acos(cosine)
        let joint = root + FigurePoint(cos(a), sin(a)) * l1
        let end = root + FigurePoint(cos(base), sin(base)) * d
        let u = end - joint
        let fixed = joint + u * (l2 / max(u.length, 0.0001))
        return FigureLimb(root: root, joint: joint, end: fixed, reached: abs(raw - d) < 1.5)
    }

    static func chain(_ root: FigurePoint, _ angles: [Double], _ l1: Double, _ l2: Double) -> FigureLimb {
        let joint = root + .direction(angles.first ?? 180) * l1
        return FigureLimb(root: root, joint: joint, end: joint + .direction(angles.last ?? 180) * l2)
    }

    static func fill(_ pose: MovementPose, from first: MovementPose) -> MovementPose {
        var p = pose
        if p.hip == nil, p.sh == nil, p.trap == nil, p.rack == nil { p.hip = first.hip; p.sh = first.sh; p.trap = first.trap; p.rack = first.rack }
        p.torso = p.torso ?? first.torso; p.curl = p.curl ?? first.curl; p.head = p.head ?? first.head; p.shrug = p.shrug ?? first.shrug
        if p.hN == nil, p.aN == nil { p.hN = first.hN; p.aN = first.aN }
        if p.hF == nil, p.aF == nil { p.hF = first.hF; p.aF = first.aF }
        if p.fN == nil, p.lN == nil { p.fN = first.fN; p.lN = first.lN }
        if p.fF == nil, p.lF == nil { p.fF = first.fF; p.lF = first.lF }
        p.ftN = p.ftN ?? first.ftN; p.ftF = p.ftF ?? first.ftF
        return p
    }

    static func mix(_ a: MovementPose, _ b: MovementPose, _ t: Double) -> MovementPose {
        func n(_ x: Double?, _ y: Double?) -> Double? { guard let x, let y else { return x ?? y }; return x + (y - x) * t }
        func p(_ x: FigurePoint?, _ y: FigurePoint?) -> FigurePoint? { guard let x, let y else { return x ?? y }; return FigurePoint.mix(x, y, t) }
        func l(_ x: [Double]?, _ y: [Double]?) -> [Double]? { guard let x, let y else { return x ?? y }; return zip(x, y).map { $0 + ($1 - $0) * t } }
        return MovementPose(hip: p(a.hip, b.hip), sh: p(a.sh, b.sh), trap: p(a.trap, b.trap), rack: p(a.rack, b.rack),
                            torso: n(a.torso, b.torso), curl: n(a.curl, b.curl), head: n(a.head, b.head), shrug: n(a.shrug, b.shrug),
                            hN: p(a.hN, b.hN), hF: p(a.hF, b.hF), fN: p(a.fN, b.fN), fF: p(a.fF, b.fF),
                            aN: l(a.aN, b.aN), aF: l(a.aF, b.aF), lN: l(a.lN, b.lN), lF: l(a.lF, b.lF),
                            ftN: n(a.ftN, b.ftN), ftF: n(a.ftF, b.ftF))
    }

    /// Seconds for one full loop.
    public static func period(_ t: MovementTemplate) -> Double {
        let n = t.poses.count
        if n < 2 { return max(t.dur, 0.1) }
        return max(t.dur, 0.1) * Double((t.cycle == true) ? n : 2 * (n - 1))
    }

    /// The pose at `phase` (0...1 of one loop), eased, with a short hold on each key pose.
    public static func pose(_ t: MovementTemplate, phase: Double) -> MovementPose {
        let first = t.poses.first ?? MovementPose()
        let n = t.poses.count
        if n < 2 { return first }
        var order = Array(0..<n)
        if t.cycle == true { order.append(0) } else { order += Array((0..<(n - 1)).reversed()) }
        let steps = order.count - 1
        let p = (phase - floor(phase)) * Double(steps)
        let i = min(steps - 1, Int(p))
        let raw = max(0, min(1, (p - Double(i) - 0.1) / 0.8))
        let eased = raw * raw * (3 - 2 * raw)
        return mix(fill(t.poses[order[i]], from: first), fill(t.poses[order[i + 1]], from: first), eased)
    }

    /// The two poses shown when motion is off.
    public static func stillPoses(_ t: MovementTemplate) -> [MovementPose] {
        let first = t.poses.first ?? MovementPose()
        guard t.poses.count > 1 else { return [first] }
        let end = t.cycle == true ? t.poses.count / 2 : t.poses.count - 1
        return [first, fill(t.poses[end], from: first)]
    }

    public static func skeleton(_ t: MovementTemplate, _ pose: MovementPose) -> FigureSkeleton {
        let front = t.isFront
        let torso = pose.torso ?? 0
        let curl = pose.curl ?? 0
        let up = FigurePoint.direction(torso)
        let upper = FigurePoint.direction(torso + curl)
        // Toward the chest, in side view.
        let ahead = FigurePoint.direction(torso + curl + 90)
        let span = up * FigureBone.halfTorso + upper * FigureBone.halfTorso
        var hip: FigurePoint
        if let h = pose.hip { hip = h }
        else if let s = pose.sh { hip = s - span }
        else if let s = pose.trap { hip = s + ahead * 5 - span }
        else if let s = pose.rack { hip = s - ahead * 7 - span }
        else { hip = FigurePoint(80, 65) }
        if let pivot = t.pivot, let radius = t.radius {
            let v = hip - pivot
            hip = pivot + v * (radius / max(v.length, 0.0001))
        }
        let mid = hip + up * FigureBone.halfTorso
        let shoulder = mid + upper * FigureBone.halfTorso
        let head = shoulder + .direction(torso + curl + (pose.head ?? 0)) * FigureBone.neck
        let lift = FigurePoint(0, -(pose.shrug ?? 0))
        let side = FigurePoint.direction(torso + 90)
        // In side view the far side sits a touch up and back so it can be seen.
        let depth = front ? FigurePoint(0, 0) : FigurePoint(1.5, -1.5)
        let shN = front ? shoulder + side * 10 + lift : shoulder + lift
        let shF = front ? shoulder - side * 10 + lift : shoulder + lift + depth
        let hipN = front ? hip + side * 5.5 : hip
        let hipF = front ? hip - side * 5.5 : hip + depth
        let axis = hip.x
        func mirrored(_ p: FigurePoint) -> FigurePoint { front ? FigurePoint(2 * axis - p.x, p.y) : p + depth }
        func flipped(_ a: [Double]) -> [Double] { front ? a.map { -$0 } : a }
        let bendAN = t.bend?.aN ?? (front ? -1 : 1)
        let bendAF = t.bend?.aF ?? (front ? -bendAN : bendAN)
        let bendLN = t.bend?.lN ?? -1
        let bendLF = t.bend?.lF ?? (front ? -bendLN : bendLN)

        let armN: FigureLimb
        if let h = pose.hN { armN = reach(shN, h, FigureBone.upperArm, FigureBone.forearm, bendAN) }
        else { armN = chain(shN, pose.aN ?? [180, 180], FigureBone.upperArm, FigureBone.forearm) }
        let armF: FigureLimb
        if let h = pose.hF { armF = reach(shF, h, FigureBone.upperArm, FigureBone.forearm, bendAF) }
        else if let a = pose.aF { armF = chain(shF, a, FigureBone.upperArm, FigureBone.forearm) }
        else if let h = pose.hN { armF = reach(shF, mirrored(h), FigureBone.upperArm, FigureBone.forearm, bendAF) }
        else { armF = chain(shF, flipped(pose.aN ?? [180, 180]), FigureBone.upperArm, FigureBone.forearm) }
        let legN: FigureLimb
        if let f = pose.fN { legN = reach(hipN, f, FigureBone.thigh, FigureBone.shin, bendLN) }
        else { legN = chain(hipN, pose.lN ?? [180, 180], FigureBone.thigh, FigureBone.shin) }
        let legF: FigureLimb
        if let f = pose.fF { legF = reach(hipF, f, FigureBone.thigh, FigureBone.shin, bendLF) }
        else if let a = pose.lF { legF = chain(hipF, a, FigureBone.thigh, FigureBone.shin) }
        else if let f = pose.fN { legF = reach(hipF, mirrored(f), FigureBone.thigh, FigureBone.shin, bendLF) }
        else { legF = chain(hipF, flipped(pose.lN ?? [180, 180]), FigureBone.thigh, FigureBone.shin) }

        let ftN = pose.ftN ?? (front ? 115 : 90)
        let ftF = pose.ftF ?? (front ? -ftN : ftN)
        let length = front ? 5.0 : FigureBone.foot
        return FigureSkeleton(hip: hip, mid: mid, shoulder: shoulder, head: head, armN: armN, armF: armF, legN: legN, legF: legF,
                              toeN: legN.end + .direction(ftN) * length, toeF: legF.end + .direction(ftF) * length, torso: torso + curl)
    }

    // MARK: Shapes

    static func point(_ ref: PropRef?, _ s: FigureSkeleton) -> FigurePoint {
        guard let ref else { return FigurePoint(0, 0) }
        var base = ref.p ?? FigurePoint(0, 0)
        if let j = ref.j {
            let ahead = FigurePoint.direction(s.torso + 90)
            switch j {
            case "handN": base = s.armN.end
            case "handF": base = s.armF.end
            case "hands": base = FigurePoint.mix(s.armN.end, s.armF.end, 0.5)
            case "elbowN": base = s.armN.joint
            case "footN": base = s.legN.end
            case "footF": base = s.legF.end
            case "toeN": base = s.toeN
            case "toeF": base = s.toeF
            case "kneeN": base = s.legN.joint
            case "kneeF": base = s.legF.joint
            case "shinN": base = FigurePoint.mix(s.legN.joint, s.legN.end, 0.85)
            case "shinF": base = FigurePoint.mix(s.legF.joint, s.legF.end, 0.85)
            case "thighN": base = FigurePoint.mix(s.legN.root, s.legN.joint, 0.7)
            case "hip": base = s.hip
            case "mid": base = s.mid
            case "sh": base = s.shoulder
            case "trap": base = s.shoulder - ahead * 5
            case "rack": base = s.shoulder + ahead * 7
            case "chest": base = FigurePoint.mix(s.mid, s.shoulder, 0.5) + ahead * 8
            case "back": base = FigurePoint.mix(s.mid, s.shoulder, 0.5) - ahead * 8
            case "lap": base = s.hip + ahead * 8
            case "head": base = s.head
            default: break
            }
        }
        return base + (ref.d ?? FigurePoint(0, 0))
    }

    public static func shapes(_ t: MovementTemplate, _ pose: MovementPose) -> [FigureShape] {
        let s = skeleton(t, pose)
        let front = t.isFront
        var out: [FigureShape] = []
        func line(_ pts: [FigurePoint], _ w: Double, _ role: FigureRole) { out.append(FigureShape(kind: .line, points: pts, size: w, role: role)) }
        func dot(_ p: FigurePoint, _ r: Double, _ role: FigureRole) { out.append(FigureShape(kind: .circle, points: [p], size: r, role: role)) }
        if t.floor != false { line([FigurePoint(20, 120), FigurePoint(140, 120)], 1.5, .floor) }

        func props(_ layer: Int) {
            for p in t.props ?? [] {
                let held = ["plate", "barbell", "dumbbell", "dumbbellEnd", "kettlebell"].contains(p.k)
                if (p.z ?? (held ? 2 : 0)) != layer { continue }
                let a = point(p.a, s)
                switch p.k {
                case "line": line([a, point(p.b, s)], p.w ?? 4, p.role ?? .steel)
                case "dot": dot(a, p.r ?? 3, p.role ?? .steel)
                case "poly": out.append(FigureShape(kind: .polygon, points: (p.pts ?? []).map { point($0, s) }, size: 0, role: p.role ?? .pad))
                case "plate":
                    let r = p.r ?? 12
                    dot(a, r, .plateSoft)
                    out.append(FigureShape(kind: .ring, points: [a], size: r - 1, role: .plate))
                    dot(a, 2.5, .steel)
                case "barbell":
                    let b = point(p.b, s)
                    let v = b - a
                    let u = v.length > 0.01 ? v * (1 / v.length) : FigurePoint(1, 0)
                    let n = FigurePoint(-u.y, u.x)
                    let e = p.w ?? 16
                    let r = p.r ?? 10
                    line([a - u * e, b + u * e], 2.5, .steel)
                    for c in [a - u * (e - 4), b + u * (e - 4)] { line([c - n * r, c + n * r], 4.5, .plate) }
                case "dumbbell", "dumbbellEnd":
                    var ang = p.ang
                    if ang == nil, let j = p.a?.j {
                        let limb = j == "handF" ? s.armF : s.armN
                        let v = limb.end - limb.joint
                        ang = atan2(v.x, -v.y) * 180 / .pi + 90
                    }
                    if p.k == "dumbbellEnd" { dot(a, p.r ?? 4.5, .plate); dot(a, 1.6, .steel) } else {
                        let u = FigurePoint.direction(ang ?? 90)
                        let n = FigurePoint(-u.y, u.x)
                        let r = p.r ?? 4
                        line([a - u * 5, a + u * 5], r >= 5 ? 4 : 2.5, .steel)
                        for c in [a - u * 5.5, a + u * 5.5] { line([c - n * r, c + n * r], max(4, r * 1.1), .plate) }
                    }
                case "kettlebell":
                    var ang = p.ang
                    if ang == nil {
                        let limb = p.a?.j == "handF" ? s.armF : s.armN
                        let v = limb.end - limb.joint
                        ang = atan2(v.x, -v.y) * 180 / .pi
                    }
                    let u = FigurePoint.direction(ang ?? 180)
                    out.append(FigureShape(kind: .ring, points: [a + u * 2], size: 3.5, role: .dark))
                    dot(a + u * 9, p.r ?? 6, .plate)
                case "cable":
                    line([a, point(p.b, s)], 1, .cable)
                    dot(a, 3, .steel); dot(a, 1, .dark)
                case "band": line([a, point(p.b, s)], p.w ?? 2.2, .band)
                case "stack":
                    // a = top centre of the plate stack; it rises to the floor.
                    var y = a.y
                    line([FigurePoint(a.x, a.y - 12), FigurePoint(a.x, 118)], 1.5, .steel)
                    while y < 116 { line([FigurePoint(a.x - 6, y), FigurePoint(a.x + 6, y)], 3, .dark); y += 4.5 }
                default: break
                }
            }
        }

        func arm(_ l: FigureLimb, _ role: FigureRole, outline: Bool) {
            if outline { line([l.root, l.joint, l.end], 8, .gap) }
            line([l.root, l.joint], 6.2, role)
            line([l.joint, l.end], 5, role)
            dot(l.end, 3, role)
        }
        func leg(_ l: FigureLimb, _ toe: FigurePoint, _ role: FigureRole, outline: Bool) {
            if outline { line([l.root, l.joint, l.end], 11, .gap) }
            line([l.root, l.joint], 9.2, role)
            line([l.joint, l.end], 6.8, role)
            let heel = front ? l.end : l.end - (toe - l.end) * 0.2
            line([heel, toe], 4.6, role)
        }
        func trunk() {
            dot(s.head, FigureBone.headRadius, .body)
            line([s.shoulder, s.head], 5, .body)
            if front {
                let side = FigurePoint.direction(s.torso + 90)
                out.append(FigureShape(kind: .polygon, points: [s.shoulder - side * 10, s.shoulder + side * 10, s.hip + side * 6.5, s.hip - side * 6.5], size: 0, role: .body))
                line([s.shoulder - side * 10, s.shoulder + side * 10], 7, .body)
                line([s.hip - side * 5, s.hip + side * 5], 9, .body)
            } else {
                line([s.hip, s.mid], 12, .body)
                line([s.mid, s.shoulder], 13, .body)
            }
        }

        props(0)
        if front {
            leg(s.legF, s.toeF, .body, outline: false)
            leg(s.legN, s.toeN, .body, outline: false)
            props(1)
            trunk()
            arm(s.armF, .body, outline: true)
            arm(s.armN, .body, outline: true)
        } else {
            leg(s.legF, s.toeF, .far, outline: false)
            arm(s.armF, .far, outline: false)
            props(1)
            trunk()
            leg(s.legN, s.toeN, .body, outline: true)
            arm(s.armN, .body, outline: true)
        }
        props(2)
        return out
    }

    /// Room the whole loop needs, so the figure does not jump while it moves.
    public static func bounds(_ t: MovementTemplate) -> FigureBox {
        var box = FigureBox(minX: 160, minY: 130, maxX: 0, maxY: 0)
        for i in 0...16 {
            for shape in shapes(t, pose(t, phase: Double(i) / 16)) where shape.role != .floor {
                let pad = shape.kind == .line ? shape.size / 2 : shape.size
                for p in shape.points {
                    box.minX = min(box.minX, p.x - pad); box.maxX = max(box.maxX, p.x + pad)
                    box.minY = min(box.minY, p.y - pad); box.maxY = max(box.maxY, p.y + pad)
                }
            }
        }
        if t.floor != false { box.maxY = max(box.maxY, 121) }
        return box
    }
}

public struct MovementLibrary: Codable, Sendable {
    public var templates: [String: MovementTemplate]
    /// Exercise id to template id. Exercises without an honest drawing are left out.
    public var map: [String: String]

    public func template(for exerciseId: String) -> MovementTemplate? { map[exerciseId].flatMap { templates[$0] } }

    public static let shared: MovementLibrary = {
        guard let url = Bundle.module.url(forResource: "movements", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let library = try? JSONDecoder().decode(MovementLibrary.self, from: data)
        else { return MovementLibrary(templates: [:], map: [:]) }
        return library
    }()
}
