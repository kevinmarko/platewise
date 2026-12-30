import AppIntents
import PlatewiseKit

/// Runs one Shortcuts action against the live model and returns what to say.
@MainActor private func runShortcut(_ action: (AppModel) -> ShortcutReply) async -> String {
    guard let model = IntentsBridge.model else { return "Open Platewise and try again." }
    let reply = action(model)
    if reply.openWorkout { IntentsBridge.showWorkout() }
    // The app may be suspended as soon as this returns. Adding 0 seconds only waits for the Lock Screen and the notification to be up to date.
    await RestCommands.run(.add(0))
    return reply.text
}

struct StartNextWorkoutIntent: AppIntent {
    static let title: LocalizedStringResource = "Start My Next Workout"
    static let description: IntentDescription? = IntentDescription("Starts the next workout of your routine for Today.")
    static let openAppWhenRun: Bool = true

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let text: String = await runShortcut { $0.startNextFromShortcut() }
        return .result(dialog: "\(text)")
    }
}

struct RoutineWorkoutEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Workout"
    static let defaultQuery = RoutineWorkoutQuery()

    var id: String
    var title: String
    var routineName: String
    init(_ w: ShortcutWorkout) { id = w.id; title = w.title; routineName = w.routineName }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", subtitle: "\(routineName)")
    }
}

struct RoutineWorkoutQuery: EntityStringQuery {
    @MainActor func entities(for identifiers: [String]) async throws -> [RoutineWorkoutEntity] {
        all().filter { identifiers.contains($0.id) }
    }
    @MainActor func suggestedEntities() async throws -> [RoutineWorkoutEntity] { all() }
    @MainActor func entities(matching string: String) async throws -> [RoutineWorkoutEntity] {
        (IntentsBridge.model?.shortcutWorkouts(matching: string) ?? []).map { RoutineWorkoutEntity($0) }
    }
    @MainActor private func all() -> [RoutineWorkoutEntity] {
        (IntentsBridge.model?.shortcutWorkouts ?? []).map { RoutineWorkoutEntity($0) }
    }
}

struct StartWorkoutIntent: AppIntent {
    static let title: LocalizedStringResource = "Start a Workout"
    static let description: IntentDescription? = IntentDescription("Starts one workout from your routines.")
    static let openAppWhenRun: Bool = true

    @Parameter(title: "Workout") var workout: RoutineWorkoutEntity

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let id: String = workout.id
        let text: String = await runShortcut { $0.startFromShortcut(id) }
        return .result(dialog: "\(text)")
    }
}

struct LogSetIntent: AppIntent {
    static let title: LocalizedStringResource = "Log This Set"
    static let description: IntentDescription? = IntentDescription("Logs the current set with the weight and reps shown, and says what is next.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let text: String = await runShortcut { model in
            // The exercise picked by hand and the numbers typed on the workout screen are not in the saved workout.
            let memory: WorkoutMemory = WorkoutMemory.shared
            let onScreen: ShortcutShown? = model.active.flatMap { memory.shown(for: $0.id) }
            let before: Int = model.loggedSets
            let reply: ShortcutReply = model.logCurrentSetFromShortcut(onScreen: onScreen)
            // As the Log Set button does: the next set comes from the plan again.
            if model.loggedSets > before { memory.select(nil) }
            return reply
        }
        return .result(dialog: "\(text)")
    }
}

struct SkipRestShortcutIntent: AppIntent {
    static let title: LocalizedStringResource = "Skip My Rest"
    static let description: IntentDescription? = IntentDescription("Ends the rest timer.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let text: String = await runShortcut { $0.skipRestFromShortcut() }
        return .result(dialog: "\(text)")
    }
}

struct AddRestShortcutIntent: AppIntent {
    static let title: LocalizedStringResource = "Add Rest Time"
    static let description: IntentDescription? = IntentDescription("Adds time to the rest timer.")

    @Parameter(title: "Seconds", default: 30) var seconds: Int

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let extra: Int = seconds
        let text: String = await runShortcut { $0.addRestFromShortcut(extra) }
        return .result(dialog: "\(text)")
    }
}

struct WeekSummaryIntent: AppIntent {
    static let title: LocalizedStringResource = "How Is My Week"
    static let description: IntentDescription? = IntentDescription("Says how many workouts you have done this week and what is next.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let text: String = await runShortcut { $0.weekFromShortcut() }
        return .result(dialog: "\(text)")
    }
}

struct PlatewiseShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartNextWorkoutIntent(), phrases: [
            "Start my next workout in \(.applicationName)",
            "Start my workout in \(.applicationName)",
            "Start a \(.applicationName) workout",
        ], shortTitle: "Start next workout", systemImageName: "dumbbell")
        AppShortcut(intent: StartWorkoutIntent(), phrases: [
            "Start \(\.$workout) in \(.applicationName)",
            "Start a workout from my routines in \(.applicationName)",
        ], shortTitle: "Start a workout", systemImageName: "list.bullet.rectangle")
        AppShortcut(intent: LogSetIntent(), phrases: [
            "Log this set in \(.applicationName)",
            "Log my set in \(.applicationName)",
        ], shortTitle: "Log this set", systemImageName: "checkmark.circle")
        AppShortcut(intent: SkipRestShortcutIntent(), phrases: [
            "Skip rest in \(.applicationName)",
            "Skip my rest in \(.applicationName)",
        ], shortTitle: "Skip rest", systemImageName: "forward.end")
        AppShortcut(intent: AddRestShortcutIntent(), phrases: [
            "Add rest in \(.applicationName)",
            "Give me more rest in \(.applicationName)",
        ], shortTitle: "Add rest", systemImageName: "timer")
        AppShortcut(intent: WeekSummaryIntent(), phrases: [
            "How is my week in \(.applicationName)",
            "How is my \(.applicationName) week",
        ], shortTitle: "How is my week", systemImageName: "calendar")
    }
}
