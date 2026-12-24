import Foundation

// Guided warm-ups and cool-downs. The words live in Resources/stretches.json; this file picks a short
// sequence for the muscles in a workout and works out, from the clock, where someone is in it.
// Nothing here is saved: stretches are not part of the workout history.

public enum StretchKind: String, Codable, CaseIterable, Sendable {
    /// Gentle movements before a workout.
    case warmUp = "warmup"
    /// Still holds after it.
    case coolDown = "cooldown"

    public var title: String { self == .warmUp ? "Warm Up" : "Cool Down" }
    public var noun: String { self == .warmUp ? "warm-up" : "cool-down" }
    public var doneTitle: String { self == .warmUp ? "Warm-up Done" : "Cool-down Done" }
}

public struct Stretch: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var kind: StretchKind
    public var name: String
    /// The first is the main one.
    public var muscles: [Muscle]
    /// Per side when `perSide`.
    public var seconds: Int
    public var perSide: Bool?
    /// One or two short instructions.
    public var lines: [String]
}

public enum StretchSide: String, Hashable, Sendable {
    case left, right
    public var label: String { self == .left ? "Left side" : "Right side" }
}

/// One timed part of a sequence: a whole stretch, or one side of it.
public struct StretchStep: Identifiable, Hashable, Sendable {
    public var stretch: Stretch
    public var side: StretchSide?
    /// Seconds to get into position before the time starts.
    public var ready: Int

    public var id: String { stretch.id + (side?.rawValue ?? "") }
    public var seconds: Int { stretch.seconds }
    public var duration: Int { ready + seconds }
    public var title: String { side.map { "\(stretch.name), \($0.label.lowercased())" } ?? stretch.name }
}

public enum StretchLibrary {
    public static let shared: [Stretch] = {
        guard let url = Bundle.module.url(forResource: "stretches", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Stretch].self, from: data)
        else { return [] }
        return list
    }()
}

public enum StretchPicker {
    /// The lengths on offer, in minutes.
    public static let lengths = [3, 5, 8]
    static let readySeconds = 6
    static let switchSeconds = 4
    /// A sequence stops once it is this close under the chosen length, and may run this far over,
    /// which leaves room for a third two-sided hold in three minutes.
    static let under = 20, over = 30
    /// Every warm-up opens with this, to get moving.
    static let opener = "march-in-place"

    /// Sets per muscle: a main muscle counts in full, a helping one half.
    public static func muscles(_ work: [(exercise: Exercise, sets: Int)]) -> [Muscle: Double] {
        var out: [Muscle: Double] = [:]
        for item in work {
            let sets = Double(max(1, item.sets))
            for m in item.exercise.primary { out[m, default: 0] += sets }
            for m in item.exercise.secondary { out[m, default: 0] += sets / 2 }
        }
        return out
    }

    public static func steps(for stretch: Stretch) -> [StretchStep] {
        guard stretch.perSide == true else { return [StretchStep(stretch: stretch, side: nil, ready: readySeconds)] }
        return [StretchStep(stretch: stretch, side: .left, ready: readySeconds),
                StretchStep(stretch: stretch, side: .right, ready: switchSeconds)]
    }

    public static func seconds(_ steps: [StretchStep]) -> Int { steps.reduce(0) { $0 + $1.duration } }

    /// A sequence of about `minutes`, favouring the muscles with the most sets. The same input always
    /// gives the same result. With no muscles, it covers the whole body.
    public static func sequence(_ kind: StretchKind, muscles: [Muscle: Double], minutes: Int,
                                library: [Stretch] = StretchLibrary.shared) -> [StretchStep] {
        let budget = minutes * 60
        var pool = library.filter { $0.kind == kind }
        var picked: [Stretch] = []
        var covered: [Muscle: Int] = [:]
        var total = 0

        func take(_ i: Int) {
            let s = pool.remove(at: i)
            picked.append(s)
            total += seconds(steps(for: s))
            for m in s.muscles { covered[m, default: 0] += 1 }
        }
        /// Each time a muscle is covered it counts for less, so the sequence spreads out. The small
        /// floor lets the rest of the body fill any time left over.
        func value(_ s: Stretch) -> Double {
            var sum = 0.0
            for (place, m) in s.muscles.enumerated() {
                let want = (muscles[m] ?? 0) + 0.01
                sum += want * (place == 0 ? 1 : 0.5) / Double(1 + 2 * (covered[m] ?? 0))
            }
            return sum
        }

        if kind == .warmUp, let i = pool.firstIndex(where: { $0.id == opener }) { take(i) }
        while total < budget - under {
            var best: (index: Int, value: Double)?
            for (i, s) in pool.enumerated() where total + seconds(steps(for: s)) <= budget + over {
                let v = value(s)
                if v > (best?.value ?? -1) { best = (i, v) }
            }
            guard let best else { break }
            take(best.index)
        }

        // Shown in the library's order, which runs from standing to the floor.
        let chosen = Set(picked.map(\.id))
        return library.filter { chosen.contains($0.id) }.flatMap(steps)
    }
}

/// Where someone is in a sequence. It only remembers when it started, so it stays right after the
/// app has been in the background.
public struct StretchTimer: Hashable, Sendable {
    public struct Position: Hashable, Sendable {
        public var index: Int
        /// True while getting into position.
        public var gettingReady: Bool
        /// Seconds left of getting ready, or of the stretch itself.
        public var left: Double
    }

    public let steps: [StretchStep]
    private var startedAt: Millis
    private var pausedAt: Millis?
    /// Going back this soon into a step goes to the one before; later, it starts the step again.
    static let restartAfter = 3.0

    public init(steps: [StretchStep], now: Millis = nowMs()) {
        self.steps = steps; startedAt = now
    }

    public var isPaused: Bool { pausedAt != nil }
    public var total: Int { StretchPicker.seconds(steps) }

    public func elapsed(at now: Millis = nowMs()) -> Double {
        min(Double(total), max(0, ((pausedAt ?? now) - startedAt) / 1000))
    }

    /// nil once the last stretch is over.
    public func position(at now: Millis = nowMs()) -> Position? {
        var into = elapsed(at: now)
        for (i, step) in steps.enumerated() {
            if into < Double(step.ready) { return Position(index: i, gettingReady: true, left: Double(step.ready) - into) }
            if into < Double(step.duration) { return Position(index: i, gettingReady: false, left: Double(step.duration) - into) }
            into -= Double(step.duration)
        }
        return nil
    }

    public mutating func pause(at now: Millis = nowMs()) {
        if pausedAt == nil { pausedAt = now }
    }
    public mutating func resume(at now: Millis = nowMs()) {
        guard let p = pausedAt else { return }
        startedAt += max(0, now - p); pausedAt = nil
    }
    public mutating func skip(at now: Millis = nowMs()) {
        guard let here = position(at: now) else { return }
        seek(to: here.index + 1, at: now)
    }
    public mutating func back(at now: Millis = nowMs()) {
        guard let here = position(at: now) else { return seek(to: steps.count - 1, at: now) }
        let into = elapsed(at: now) - Double(start(of: here.index))
        seek(to: into > Self.restartAfter ? here.index : here.index - 1, at: now)
    }

    private func start(of index: Int) -> Int { StretchPicker.seconds(Array(steps.prefix(max(0, index)))) }
    private mutating func seek(to index: Int, at now: Millis) {
        startedAt = (pausedAt ?? now) - Double(start(of: index)) * 1000
    }

    /// What to say aloud on arriving at a position. nil is the end.
    public func announcement(_ position: Position?, kind: StretchKind) -> String {
        guard let position, steps.indices.contains(position.index) else { return "\(kind.doneTitle)." }
        let step = steps[position.index]
        guard position.gettingReady else { return "Start. \(step.title), \(step.seconds) seconds." }
        return "Get ready: \(step.title). \(step.stretch.lines.joined(separator: " "))"
    }
}

public extension AppModel {
    /// The muscles of the workout in progress, or else of `day`.
    func stretchMuscles(today day: RoutineDay?) -> [Muscle: Double] {
        if let active { return stretchMuscles(of: active) }
        return StretchPicker.muscles((day?.exercises ?? []).compactMap { e in exercise(e.exerciseId).map { (exercise: $0, sets: e.sets) } })
    }
    func stretchMuscles(of session: Session) -> [Muscle: Double] {
        StretchPicker.muscles(session.exercises.compactMap { e in
            exercise(e.exerciseId).map { (exercise: $0, sets: e.sets.filter { $0.type != .warmup }.count) }
        })
    }
}
