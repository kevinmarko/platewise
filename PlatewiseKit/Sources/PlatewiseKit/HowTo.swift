import Foundation

// Step-by-step guides. The words live in Resources/howto.json; this file times them against the
// drawn figure, so the app, the Watch and the tests agree on what is on screen at any moment.

public struct HowToGuide: Codable, Hashable, Sendable {
    public var setup: String
    /// Two steps: out to the far pose, then back. One step: a hold or a carry.
    public var steps: [String]
    public var mistakes: [String]
    /// Cardio: one step that is kept up for minutes, not a hold.
    public var ongoing: Bool?

    public var isHold: Bool { steps.count == 1 }
}

public enum HowToLibrary {
    /// Exercise id to guide. Custom exercises have none.
    public static let shared: [String: HowToGuide] = {
        guard let url = Bundle.module.url(forResource: "howto", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let guides = try? JSONDecoder().decode([String: HowToGuide].self, from: data)
        else { return [:] }
        return guides
    }()

    public static func guide(for exerciseId: String) -> HowToGuide? { shared[exerciseId] }
}

/// One captioned part of the walkthrough, and which part of the figure's loop plays under it.
public struct HowToChapter: Hashable, Sendable, Identifiable {
    public var id: Int
    public var title: String
    public var text: String
    /// Where in the movement loop (0...1) the figure starts and ends. Equal values: it stands still.
    public var from: Double
    public var to: Double
    /// Seconds spent getting from `from` to `to`.
    public var motion: Double
    /// Seconds the chapter is on screen, the motion included.
    public var seconds: Double
    /// Walking: the figure keeps going round for as long as the chapter lasts.
    public var repeats: Bool

    /// The figure's place in its loop, `elapsed` seconds into this chapter.
    public func phase(after elapsed: Double) -> Double {
        guard motion > 0, to > from else { return from }
        let t = max(0, elapsed) / motion
        return from + (to - from) * (repeats ? t.truncatingRemainder(dividingBy: 1) : min(1, t))
    }
}

public struct HowToWalkthrough: Hashable, Sendable {
    public let chapters: [HowToChapter]

    /// The demonstration runs a little slower than a working rep.
    static let slow = 1.4

    public init(guide: HowToGuide, template: MovementTemplate?) {
        var out: [HowToChapter] = []
        func add(_ title: String, _ text: String, _ from: Double, _ to: Double, repeats: Bool = false) {
            var motion = 0.0
            if let template, to > from {
                motion = max(1.6, MovementSolver.period(template) * (to - from) * Self.slow)
            }
            // Long enough to read, and long enough to see the movement finish.
            let reading = 1.5 + Double(text.split(separator: " ").count) * 0.33
            let seconds = max(repeats ? motion * 2 : motion + 0.8, reading, 3)
            out.append(HowToChapter(id: out.count, title: title, text: text, from: from, to: to,
                                    motion: motion, seconds: seconds, repeats: repeats))
        }

        add("Set up", guide.setup, 0, 0)
        let cycle = template?.cycle == true
        if guide.isHold {
            // A cycle here is walking. Otherwise move into the far pose once and stay there.
            add(guide.ongoing == true ? "Keep going" : cycle ? "Walk" : "Hold", guide.steps[0], 0, cycle ? 1 : 0.5, repeats: cycle)
        } else if guide.steps.count >= 2 {
            // A cycle's first pose change is the move; the rest of the loop brings it back and swaps sides.
            let turn = cycle ? 1 / Double(max(template?.poses.count ?? 2, 2)) : 0.5
            add("Move", guide.steps[0], 0, turn)
            add("Return", guide.steps[1], turn, 1)
        }
        chapters = out
    }

    public var total: Double { chapters.reduce(0) { $0 + $1.seconds } }

    /// When a chapter begins, in seconds from the start.
    public func start(of chapter: Int) -> Double {
        chapters.prefix(max(0, chapter)).reduce(0) { $0 + $1.seconds }
    }

    /// The chapter on screen at `time`, and how far into it that is. Time wraps round.
    public func position(at time: Double) -> (chapter: Int, elapsed: Double) {
        let length = total
        guard length > 0 else { return (0, 0) }
        var left = time.truncatingRemainder(dividingBy: length)
        if left < 0 { left += length }
        for chapter in chapters {
            if left < chapter.seconds { return (chapter.id, left) }
            left -= chapter.seconds
        }
        return (max(0, chapters.count - 1), 0)
    }
}

/// The words the Listen button reads, one utterance per line so there is a breath between them.
public enum HowToSpeech {
    /// The name, each step under the title it has on screen, then the mistakes.
    /// Without a guide (an exercise you added), your own cues. Empty when there is nothing to say.
    public static func lines(name: String, guide: HowToGuide?, template: MovementTemplate?, cues: [String] = []) -> [String] {
        let body: [String]
        if let guide {
            var out = HowToWalkthrough(guide: guide, template: template).chapters.map { "\($0.title). \(sentence($0.text))" }
            if !guide.mistakes.isEmpty {
                out.append("Watch out for: " + guide.mistakes.map(sentence).joined(separator: " "))
            }
            body = out
        } else {
            body = cues.map(sentence).filter { !$0.isEmpty }
        }
        return body.isEmpty ? [] : [sentence(name)] + body
    }

    /// Ends in punctuation, so the voice stops there.
    private static func sentence(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let last = trimmed.last else { return "" }
        return ".!?".contains(last) ? trimmed : trimmed + "."
    }
}
