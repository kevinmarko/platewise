import ActivityKit
import Foundation

/// What the Lock Screen and Dynamic Island show. Compiled into the app and the widget extension.
struct WorkoutActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var exercise: String
        /// "Set 2 of 3"; empty when nothing is left.
        var position: String
        /// "2/3", for the Dynamic Island; empty when nothing is left.
        var count: String
        /// "135 lb × 8"
        var target: String
        /// nil when not resting.
        var restStart: Date?
        var restEnd: Date?
    }
    /// Lets the app recognise its own activity after a relaunch.
    var sessionId: String
    var workoutName: String
    var startedAt: Date
    /// Accent raw value.
    var accent: String
}
