import Foundation

/// The rules around "Describe it". The on-device model only writes text; everything it writes is read and limited here.
public enum RoutineDraft {
    public static let refusal = "This can't help with pain, injury, medical conditions or rehab. Please see a doctor or physical therapist."

    /// Word beginnings that point to a health question.
    private static let medical = ["pain", "hurt", "injur", "rehab", "physio", "surger", "surgic", "operation", "sciatic", "hernia", "herniat", "fractur", "torn", "tendin", "tendon", "arthrit", "scolios",
                                  "diagnos", "doctor", "disease", "cancer", "diabet", "cardiac", "hypertension", "pregnan", "postpartum", "concussion", "sprain", "medication", "dizz", "faint", "impinge", "bursitis", "slipped"]
    private static let phrases = ["heart condition", "heart attack", "heart disease", "blood pressure", "chest pain", "rotator cuff", "bad back", "bad knee", "bad shoulder", "eating disorder", "slipped disc", "lose weight fast"]

    public static func isMedical(_ text: String) -> Bool {
        let words = text.prefix(2000).lowercased().split { !$0.isLetter }.map(String.init)
        let joined = words.joined(separator: " ")
        // "painless" and "Paint" are not about pain.
        return phrases.contains { joined.contains($0) } || words.contains { w in
            medical.contains { w.hasPrefix($0) } && !w.hasPrefix("paint") && w != "painless"
        }
    }

    /// Names of the exercises the lifter can do, common ones first, short enough for the model's context.
    public static func exerciseList(_ library: [Exercise], owned: [Equipment]?, limit: Int = 130) -> String {
        ExerciseSearch.find("", in: library, owned: owned).prefix(limit)
            .map { $0.isCardio ? "\($0.name) (minutes)" : $0.measure == .seconds ? "\($0.name) (seconds)" : $0.name }
            .joined(separator: "; ")
    }

    public static func instructions(_ library: [Exercise], owned: [Equipment]?) -> String {
        """
        You write strength training routines. Use only exercises from this list, with their exact names:
        \(exerciseList(library, owned: owned))

        Reply with the routine only, in exactly this format:
        Day: Push
        Barbell bench press: 3 x 8-10, rest 120 s
        Triceps pushdown: 3 x 12, rest 60 s

        Cardio is written in minutes, such as "Treadmill run: 1 x 20 min, rest 60 s".

        Each day starts with "Day:". One exercise per line. No weights, no advice, no other text.
        """
    }

    /// Reads the model's text, limits every number and removes notes, so a draft never carries a weight.
    public static func read(_ reply: String, library: [Exercise], owned: [Equipment]?) -> ParsedRoutine {
        // "(seconds)" and "(minutes)" are our own labels in the list.
        let text = reply.replacingOccurrences(of: "(seconds)", with: "").replacingOccurrences(of: "(minutes)", with: "").replacingOccurrences(of: "`", with: "")
        return clamp(RoutineText.parse(text, library: library, owned: owned), cardio: Set(library.filter(\.isCardio).map(\.id)))
    }

    static func clamp(_ parsed: ParsedRoutine, cardio: Set<String> = []) -> ParsedRoutine {
        func limit(_ v: Int?, _ lo: Int, _ hi: Int) -> Int? { v.map { min(hi, max(lo, $0)) } }
        var out = parsed
        out.name = nil
        // Lines the model wrote around the routine are not the lifter's lines.
        out.ignored = []
        out.days = out.days.prefix(7).map { day in
            var day = day
            day.exercises = day.exercises.prefix(12).map { row in
                var row = row
                row.sets = limit(row.sets, 1, 6)
                if let id = row.exerciseId, cardio.contains(id) {
                    // Bare numbers are minutes; see RoutineText.entry.
                    row.repLo = limit(row.repLo, row.seconds ? 15 : 1, row.seconds ? 5400 : 90)
                    row.repHi = limit(row.repHi, row.seconds ? 15 : 1, row.seconds ? 5400 : 90)
                } else {
                    row.repLo = limit(row.repLo, row.seconds ? 10 : 1, row.seconds ? 240 : 30)
                    row.repHi = limit(row.repHi, row.seconds ? 10 : 1, row.seconds ? 240 : 30)
                }
                row.rir = limit(row.rir, 0, 5)
                row.restSec = limit(row.restSec, 10, 240)
                row.note = nil
                return row
            }
            return day
        }
        return out
    }
}
