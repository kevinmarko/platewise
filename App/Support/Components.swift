import SwiftUI
import PlatewiseKit

/// Big filled button. Use one per screen area.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.plateAccent) private var accent
    @Environment(\.isEnabled) private var enabled
    /// True on a coloured band, where the button turns white (black for yellow).
    var onBand = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(onBand ? (accent == .yellow ? Color.white : Color.black) : Theme.onAccent(accent))
            .background(onBand ? Theme.onAccent(accent) : Theme.plate(accent), in: RoundedRectangle(cornerRadius: 12))
            .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
    }
}
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(.primary)
            .background(Color(.secondarySystemFill), in: RoundedRectangle(cornerRadius: 12))
            .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
    }
}
extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
    static var primaryOnBand: PrimaryButtonStyle { PrimaryButtonStyle(onBand: true) }
}
extension ButtonStyle where Self == SecondaryButtonStyle { static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() } }

/// Full-width area in the accent colour. At most one per screen, at the top.
struct Band<Content: View>: View {
    @Environment(\.plateAccent) private var accent
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .foregroundStyle(Theme.onAccent(accent))
            .background(Theme.plate(accent))
    }
}

/// Number with minus and plus and direct typing. Value in display units.
struct NumberStepper: View {
    let label: String
    @Binding var value: Double
    let step: Double
    var range: ClosedRange<Double> = 0...9999
    @FocusState private var typing: Bool
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.subheadline).foregroundStyle(.secondary).accessibilityHidden(true)
            HStack(spacing: 0) {
                button("minus", "\(label), less", -step)
                TextField(label, text: $text)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.center)
                    .font(.plate(.title2))
                    .monospacedDigit()
                    .focused($typing)
                    .accessibilityLabel(label)
                button("plus", "\(label), more", step)
            }
            .frame(minHeight: 54)
            .background(Color(.secondarySystemFill), in: RoundedRectangle(cornerRadius: 12))
        }
        .onAppear { text = numText(value) }
        .onChange(of: value) { _, new in if !typing { text = numText(new) } }
        .onChange(of: text) { _, new in
            guard typing, let v = Double(new.replacingOccurrences(of: ",", with: ".")) else { return }
            value = min(range.upperBound, max(range.lowerBound, v))
        }
        .onChange(of: typing) { _, now in if !now { text = numText(value) } }
    }
    private func button(_ icon: String, _ name: String, _ change: Double) -> some View {
        Button {
            typing = false
            value = min(range.upperBound, max(range.lowerBound, value + change))
        } label: { Image(systemName: icon).font(.title3.weight(.semibold)).frame(width: 50, height: 54).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .buttonRepeatBehavior(.enabled)
            .accessibilityLabel(name)
    }
}

/// Signature: one side of the bar with the plates to load, to scale, in competition colours.
struct BarbellView: View {
    let weightKg: Double
    let barKg: Double
    let unit: WeightUnit
    var smallestPlateKg: Double = 0
    var height: CGFloat = 104

    private struct Plate: Identifiable { let id: Int; let size: Double; let tall: CGFloat; let wide: CGFloat; let color: Color; let ink: Color }
    private var load: (plates: [Double], leftover: Double) { platesPerSide(totalKg: weightKg, barKg: barKg, unit: unit, smallestKg: smallestPlateKg) }

    var body: some View {
        let u = height / 120
        ZStack(alignment: .leading) {
            HStack(spacing: 0) {
                Rectangle().frame(width: 46 * u, height: 8 * u)
                RoundedRectangle(cornerRadius: 2 * u).frame(width: 10 * u, height: 26 * u)
                RoundedRectangle(cornerRadius: 3 * u).frame(height: 14 * u)
            }
            .foregroundStyle(Theme.steel.opacity(0.9))
            HStack(spacing: 1.5 * u) { ForEach(drawn(u)) { p in plate(p, u) } }
                .padding(.leading, 58 * u)
        }
        .frame(height: height)
        .frame(maxWidth: 320 * u, alignment: .leading)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
    private func plate(_ p: Plate, _ u: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 3 * u)
            .fill(p.color)
            .overlay { RoundedRectangle(cornerRadius: 3 * u).strokeBorder(Color.white.opacity(0.85), lineWidth: 1.5) }
            .frame(width: p.wide * u, height: p.tall * u)
            .overlay {
                if p.wide >= 16 {
                    Text(numText(p.size)).font(.system(size: 11 * u, weight: .heavy)).foregroundStyle(p.ink).fixedSize().rotationEffect(.degrees(-90))
                }
            }
    }
    private func drawn(_ u: CGFloat) -> [Plate] { load.plates.enumerated().map { i, size in
        let s = spec(size); return Plate(id: i, size: size, tall: s.0, wide: s.1, color: s.2, ink: s.3)
    } }
    private func spec(_ size: Double) -> (CGFloat, CGFloat, Color, Color) {
        let red = Theme.plate(.red), blue = Theme.plate(.blue), yellow = Theme.plate(.yellow), green = Theme.plate(.green)
        if unit == .lb {
            switch size {
            case 45: return (120, 22, blue, .white)
            case 35: return (106, 19, yellow, .black)
            case 25: return (91, 17, green, .white)
            case 10: return (67, 13, Theme.plateWhite, .black)
            case 5: return (53, 11, red, .white)
            default: return (38, 9, Theme.steel, .white)
            }
        }
        switch size {
        case 25: return (120, 24, red, .white)
        case 20: return (120, 20, blue, .white)
        case 15: return (106, 18, yellow, .black)
        case 10: return (89, 16, green, .white)
        case 5: return (65, 13, Theme.plateWhite, .black)
        case 2.5: return (50, 11, red, .white)
        default: return (38, 9, Theme.steel, .white)
        }
    }
    private var spoken: String {
        let l = load
        let base = l.plates.isEmpty ? "Empty bar, \(weightText(barKg, unit))" : "Each side: \(l.plates.map(numText).joined(separator: ", ")) \(unit.rawValue)"
        return l.leftover > 0 ? "\(base). \(numText(l.leftover)) \(unit.rawValue) cannot be loaded" : base
    }
}

/// Two columns, or one at very large text sizes. Not lazy, because it is also used inside List and Form rows.
struct ChipColumns<Item: Hashable, Chip: View>: View {
    let items: [Item]
    @ViewBuilder let chip: (Item) -> Chip
    @Environment(\.dynamicTypeSize) private var typeSize
    private var perRow: Int { typeSize.isAccessibilitySize ? 1 : 2 }
    private var rows: [[Item]] { stride(from: 0, to: items.count, by: perRow).map { Array(items[$0..<min($0 + perRow, items.count)]) } }

    var body: some View {
        VStack(spacing: 8) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { item in chip(item).frame(maxWidth: .infinity) }
                    if row.count < perRow { Color.clear.frame(maxWidth: .infinity, maxHeight: 1).accessibilityHidden(true) }
                }
            }
        }
    }
}

/// "3 sets of 8 at 135 lb", or the rep range when nothing is suggested yet.
func liftText(_ re: RoutineExercise, _ ex: Exercise?, _ p: Prescription?, _ unit: WeightUnit) -> String {
    let reps = p?.reps ?? []
    let sets = reps.isEmpty ? re.sets : reps.count
    let amount = reps.isEmpty ? (re.repLo == re.repHi ? "\(re.repLo)" : "\(re.repLo) to \(re.repHi)") : (Set(reps).count == 1 ? "\(reps[0])" : reps.map { "\($0)" }.joined(separator: ", "))
    let link = Set(reps).count > 1 ? ":" : " of"
    var out = "\(plural(sets, "set"))\(link) \(amount)\(ex?.measure == .seconds ? " seconds" : "")"
    if ex?.loading == .bodyweight { if let kg = p?.weightKg, kg > 0 { out += " with \(weightText(kg, unit)) added" } }
    else if let kg = p?.weightKg { out += " at \(weightText(kg, unit))\(ex?.loading == .perHand ? " in each hand" : "")" }
    return out
}
