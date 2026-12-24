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

/// The zone next to the heart rate. Nothing while zones are off.
struct HeartZoneNow: View {
    @Environment(AppModel.self) private var model
    let bpm: Int
    var body: some View {
        if let max = model.profile?.maxHeartRate {
            let zone = HeartZone(bpm: bpm, max: max)
            HStack(spacing: 4) {
                if let zone { Circle().fill(zone.color).frame(width: 8, height: 8) }
                ViewThatFits(in: .horizontal) {
                    Text(zone?.label ?? HeartZone.belowLabel).fixedSize()
                    Text(zone?.short ?? HeartZone.belowLabel).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
        }
    }
}
