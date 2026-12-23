import PlatewiseKit
import SwiftUI
import WidgetKit

/// The one live model and router for App Intents, and the writer of the widget snapshot.
/// Like RestCommands, it is set in App.init, which also runs when the system launches the app in the background for an intent.
@MainActor enum IntentsBridge {
    private(set) static var model: AppModel?
    private(set) static var router: Router?
    private static var listedWorkouts: [ShortcutWorkout] = []

    /// Call after PhoneServices.init, which sets the model's hooks; these are added to them.
    static func connect(model: AppModel, router: Router) {
        self.model = model
        self.router = router
        let workoutChanged = model.onWorkoutChange
        model.onWorkoutChange = { active, rest in workoutChanged?(active, rest); publish() }
        let dataChanged = model.onDataChange
        model.onDataChange = { dataChanged?(); publish(); listWorkouts() }
        publish()
        listWorkouts()
    }

    static func showWorkout() {
        router?.tab = .today
        router?.showWorkout = true
    }

    private static func publish() {
        guard let model, let folder = SharedContainer.url else { return }
        if model.widgetSnapshot().write(to: folder) { WidgetCenter.shared.reloadAllTimelines() }
    }
    /// Siri learns the workout names used in "Start ... in Platewise".
    private static func listWorkouts() {
        guard let now = model?.shortcutWorkouts, now != listedWorkouts else { return }
        listedWorkouts = now
        PlatewiseShortcuts.updateAppShortcutParameters()
    }
}
