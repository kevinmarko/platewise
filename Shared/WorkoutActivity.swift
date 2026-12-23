import ActivityKit
import Foundation

/// What the Lock Screen and Dynamic Island show. Compiled into the app and the widget extension.
struct WorkoutActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var exercise: String
        /// "Set 2 of 3"
        var position: String
        /// "135 lb × 8"
        var target: String
        /// nil when not resting.
        var restStart: Date?
        var restEnd: Date?
        var finished: Bool = false
    }
    var workoutName: String
    var startedAt: Date
    /// Accent raw value.
    var accent: String
}
