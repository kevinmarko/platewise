import PlatewiseKit
import SwiftUI

extension HeartZone {
    var color: Color {
        switch self {
        case .one: .gray
        case .two: .blue
        case .three: .green
        case .four: .orange
        case .five: .red
        }
    }
}

/// The zone next to the live heart rate. Nothing while zones are off.
struct HeartZoneNow: View {
    @Environment(AppModel.self) private var model
    let bpm: Int

    var body: some View {
        if let max = model.profile?.maxHeartRate {
            let zone = HeartZone(bpm: bpm, max: max)
            HStack(spacing: 4) {
                if let zone { Circle().fill(zone.color).frame(width: 8, height: 8) }
                Text(zone?.label ?? HeartZone.belowLabel).lineLimit(1)
            }
        }
    }
}

/// Time in each zone of a finished workout. Nothing when the Watch measured none.
struct HeartZonesSection: View {
    let time: HeartZoneTime?

    var body: some View {
        if let time, !time.isEmpty {
            Section {
                ForEach(HeartZone.allCases.reversed(), id: \.self) { zone in
                    HeartZoneRow(name: zone.label, range: "\(zone.rangeText(max: time.max)) beats per minute",
                                 seconds: time[zone], total: time.total, color: zone.color)
                }
                if time.below > 0 {
                    HeartZoneRow(name: HeartZone.belowLabel, range: "Under \(HeartZone.one.lowest(max: time.max)) beats per minute",
                                 seconds: time.below, total: time.total, color: .secondary)
                }
            } header: {
                Text("Heart Rate Zones").font(.plate(.headline)).foregroundStyle(.primary)
            } footer: {
                Text("From \(spokenTime(time.total)) of readings on your Apple Watch. Zones are an estimate, based on a maximum heart rate of \(time.max).")
            }
        }
    }
}

private struct HeartZoneRow: View {
    let name: String
    let range: String
    let seconds: Int
    let total: Int
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    Text(name).fixedSize()
                    Spacer(minLength: 12)
                    clock.fixedSize()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                    clock
                }
            }
            ProgressView(value: share).tint(color)
            Text(range).font(.footnote).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(spokenTime(seconds)). \(range)")
    }

    private var clock: some View { Text(clockText(Double(seconds))).monospacedDigit() }
    private var share: Double { total > 0 ? min(1, max(0, Double(seconds) / Double(total))) : 0 }
}
