import Foundation

/// What can be measured. Raw values are what is saved, so never rename one.
public enum MeasurementKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case waist, chest, hips, upperArm = "upper-arm", thigh, calf, shoulders, neck, bodyFat = "body-fat"

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .waist: "Waist"
        case .chest: "Chest"
        case .hips: "Hips"
        case .upperArm: "Upper Arm"
        case .thigh: "Thigh"
        case .calf: "Calf"
        case .shoulders: "Shoulders"
        case .neck: "Neck"
        case .bodyFat: "Body Fat"
        }
    }
    /// Body fat is a percentage; everything else is a length.
    public var isPercent: Bool { self == .bodyFat }
}

/// One dated entry, typed in by hand.
public struct BodyMeasurement: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var at: Millis
    public var kind: MeasurementKind
    /// Centimetres, or percent for body fat.
    public var value: Double
    public init(id: String = uid(), at: Millis = nowMs(), kind: MeasurementKind, value: Double) {
        self.id = id; self.at = at; self.kind = kind; self.value = value
    }
}

/// The difference between the latest entry and an earlier one.
public struct MeasurementChange: Equatable, Sendable {
    /// In the units shown on screen; positive means the number went up.
    public var amount: Double
    /// When the earlier entry was made.
    public var since: Millis
}

/// Units, typing and changes. Lengths follow the weight setting: inches with lb, centimetres with kg.
public enum BodyMeasurements {
    public static let cmPerInch = 2.54

    /// The saved value as the number on screen.
    public static func shown(_ value: Double, _ kind: MeasurementKind, _ unit: WeightUnit) -> Double {
        let v = kind.isPercent || unit == .kg ? value : value / cmPerInch
        return jsRound(v * 20) / 20
    }
    /// "in", "cm" or "%". Spoken gives the whole word for VoiceOver.
    public static func unitName(_ kind: MeasurementKind, _ unit: WeightUnit, spoken: Bool = false) -> String {
        if kind.isPercent { return spoken ? "percent" : "%" }
        if unit == .lb { return spoken ? "inches" : "in" }
        return spoken ? "centimetres" : "cm"
    }
    public static func text(_ value: Double, _ kind: MeasurementKind, _ unit: WeightUnit, spoken: Bool = false) -> String {
        let number = numText(shown(value, kind, unit))
        let name = unitName(kind, unit, spoken: spoken)
        return kind.isPercent && !spoken ? number + name : "\(number) \(name)"
    }

    /// Whether a saved value can be a real one. Only rules out typing slips.
    public static func isValid(_ value: Double, _ kind: MeasurementKind) -> Bool {
        value.isFinite && value > 0 && (kind.isPercent ? value < 100 : value <= 500)
    }
    /// What was typed, ready to save; nil when it is not a usable number. A comma works as the decimal mark.
    public static func value(typed: String, _ kind: MeasurementKind, _ unit: WeightUnit) -> Double? {
        let clean = typed.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let typedNumber = Double(clean) else { return nil }
        let v = kind.isPercent || unit == .kg ? typedNumber : typedNumber * cmPerInch
        return isValid(v, kind) ? v : nil
    }

    // MARK: Changes
    /// Latest against the very first entry. `entries` are one kind, oldest first. nil with fewer than two.
    public static func changeSinceFirst(_ entries: [BodyMeasurement], _ unit: WeightUnit) -> MeasurementChange? {
        guard let first = entries.first, let latest = entries.last, first.id != latest.id else { return nil }
        return change(from: first, to: latest, unit)
    }
    /// Latest against where things stood `days` ago: the last entry made on or before that day.
    /// nil when there is no entry that old, or nothing newer than it.
    public static func change(overDays days: Int, _ entries: [BodyMeasurement], _ unit: WeightUnit, now: Date = Date(), calendar: Calendar = .current) -> MeasurementChange? {
        let today = calendar.startOfDay(for: now)
        guard let end = calendar.date(byAdding: .day, value: 1 - days, to: today),
              let base = entries.last(where: { $0.at < end.ms }),
              let latest = entries.last, base.id != latest.id else { return nil }
        return change(from: base, to: latest, unit)
    }
    /// Worked out from the numbers on screen, so it always adds up with them.
    private static func change(from a: BodyMeasurement, to b: BodyMeasurement, _ unit: WeightUnit) -> MeasurementChange {
        let difference = shown(b.value, b.kind, unit) - shown(a.value, a.kind, unit)
        return MeasurementChange(amount: jsRound(difference * 100) / 100, since: a.at)
    }

    /// "up 0.5 in", "down 2 points" or "no change". States the direction and nothing more.
    public static func amountText(_ amount: Double, _ kind: MeasurementKind, _ unit: WeightUnit, spoken: Bool = false) -> String {
        if amount == 0 { return "no change" }
        let size = abs(amount)
        let name = kind.isPercent ? (size == 1 ? "point" : "points") : unitName(kind, unit, spoken: spoken)
        return "\(amount > 0 ? "up" : "down") \(numText(size)) \(name)"
    }
    /// The sentences under the latest value. `day` writes a date the way the screen does.
    public static func changeLines(_ entries: [BodyMeasurement], _ unit: WeightUnit, spoken: Bool = false, now: Date = Date(), calendar: Calendar = .current, day: (Date) -> String) -> [String] {
        guard let kind = entries.first?.kind else { return [] }
        guard let all = changeSinceFirst(entries, unit) else { return ["Add another entry to see the change."] }
        var lines = ["Since your first entry on \(day(all.since.date)): \(amountText(all.amount, kind, unit, spoken: spoken))."]
        if let month = change(overDays: 30, entries, unit, now: now, calendar: calendar) {
            lines.append("Since 30 days ago, from \(day(month.since.date)): \(amountText(month.amount, kind, unit, spoken: spoken)).")
        } else {
            lines.append("No 30-day change to show yet.")
        }
        return lines
    }
}

@MainActor extension AppModel {
    /// Entries of one kind, oldest first.
    public func measurements(_ kind: MeasurementKind) -> [BodyMeasurement] { bodyMeasurements.filter { $0.kind == kind } }
    public func latestMeasurement(_ kind: MeasurementKind) -> BodyMeasurement? { bodyMeasurements.last { $0.kind == kind } }
    /// `value` is centimetres, or percent for body fat. nil, and nothing saved, when it cannot be real.
    @discardableResult public func addBodyMeasurement(_ kind: MeasurementKind, _ value: Double, at: Millis = nowMs()) -> BodyMeasurement? {
        guard BodyMeasurements.isValid(value, kind) else { return nil }
        let entry = BodyMeasurement(at: at, kind: kind, value: value)
        restoreBodyMeasurement(entry)
        return entry
    }
    /// Puts back a deleted entry. Safe to call twice.
    public func restoreBodyMeasurement(_ entry: BodyMeasurement) {
        guard !bodyMeasurements.contains(where: { $0.id == entry.id }) else { return }
        bodyMeasurements.insert(entry, at: bodyMeasurements.firstIndex { $0.at > entry.at } ?? bodyMeasurements.count)
        writeMeasurements()
    }
    public func deleteBodyMeasurement(_ id: String) {
        bodyMeasurements.removeAll { $0.id == id }
        writeMeasurements()
    }
    func writeMeasurements() {
        do { try storage.save(bodyMeasurements, to: storage.url("measurements")) }
        catch { saveError = "That change could not be saved. Your iPhone may be out of space." }
    }
}
