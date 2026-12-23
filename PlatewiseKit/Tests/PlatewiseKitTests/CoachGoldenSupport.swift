import Foundation
import XCTest
@testable import PlatewiseKit

/// Decoders for the compact golden files written by docs/golden-generator.ts.
enum Golden {
    static func load<T: Decodable>(_ name: String, as type: T.Type = T.self) throws -> T {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Goldens"), "\(name).json is missing")
        return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
    }
    static let library: [Exercise] = (try? load("library")) ?? []
    static let byId: [String: Exercise] = Dictionary(uniqueKeysWithValues: library.map { ($0.id, $0) })
    /// The files were made with this time zone; the machine running the tests may have another.
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        return c
    }()

    struct PackedSet: Decodable {
        let log: SetLog
        init(from decoder: Decoder) throws {
            var c = try decoder.unkeyedContainer()
            let types: [SetType] = [.warmup, .working, .drop, .failure]
            let type = types[try c.decode(Int.self)], kg = try c.decode(Double.self), reps = try c.decode(Int.self), rir = try c.decodeIfPresent(Int.self), flags = try c.decode(Int.self)
            log = SetLog(id: "", type: type, weightKg: kg, reps: reps, rir: rir, pain: flags & 2 != 0 ? true : flags & 4 != 0 ? false : nil, done: flags & 1 != 0)
        }
    }
    struct Prescribed: Decodable {
        let w: Double?, r: [Int], q: Int, d: Decision, t: String?
        var value: Prescription { Prescription(weightKg: w, reps: r, rir: q, decision: d, reason: t ?? "") }
    }
    struct PackedExercise: Decodable { let i: String, t: [Int]?, p: Prescribed?, s: [PackedSet] }
    struct PackedSession: Decodable {
        let i: String, t: Double, e: Double?, d: Bool?, f: Int?, r: String?, x: [PackedExercise]
        var session: Session {
            Session(id: i, name: "Day", routineId: r, startedAt: t, endedAt: e, isDeload: d, exercises: x.map { x in
                SessionExercise(id: "x", exerciseId: x.i, target: x.t.map { Target(sets: $0[0], repLo: $0[1], repHi: $0[2], rir: $0[3], restSec: $0[4]) }, prescription: x.p?.value, sets: x.s.map(\.log))
            }, fatigue: f)
        }
    }
    struct PackedDay: Decodable, Equatable {
        let n: String, x: [String]
        init(n: String, x: [String]) { self.n = n; self.x = x }
        init(_ d: RoutineDay) {
            n = d.name
            x = d.exercises.map { "\($0.exerciseId)|\($0.sets)|\($0.repLo)|\($0.repHi)|\($0.rir)|\($0.restSec)|\($0.supersetGroup ?? "")" }
        }
        /// "-" stands for no superset, so that an empty group can be told apart.
        func day() -> RoutineDay {
            RoutineDay(name: n, exercises: x.map { line in
                let f = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init), k = f[1...5].compactMap { Int($0) }
                return RoutineExercise(exerciseId: f[0], sets: k[0], repLo: k[1], repHi: k[2], rir: k[3], restSec: k[4], supersetGroup: f[6] == "-" ? nil : f[6])
            })
        }
    }
}
func near(_ a: Double?, _ b: Double?) -> Bool {
    guard let a, let b else { return a == nil && b == nil }
    return abs(a - b) <= 1e-6
}
