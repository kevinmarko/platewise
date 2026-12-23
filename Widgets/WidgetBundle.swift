import SwiftUI
import WidgetKit

@main
struct PlatewiseWidgetBundle: WidgetBundle {
    var body: some Widget {
        NextWorkoutWidget()
        ThisWeekWidget()
        NextAndWeekWidget()
        WorkoutLiveActivity()
    }
}
