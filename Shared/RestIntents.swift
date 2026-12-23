import AppIntents
import Foundation

/// Buttons on the Live Activity. A LiveActivityIntent runs in the app's process, which the system launches in the
/// background when needed, so no app group is involved. The widget extension only needs the types to build its buttons.
enum RestCommand { case add(Int), skip }

@MainActor enum RestCommands {
    /// Set in PhoneServices.init, which App.init calls, so it is in place before an intent can run. Always nil in the widget extension.
    static var handler: (@MainActor (RestCommand) async -> Void)?
    static func run(_ command: RestCommand) async { await handler?(command) }
}

struct AddRestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Add 15 Seconds of Rest"
    static let isDiscoverable: Bool = false
    func perform() async throws -> some IntentResult {
        await RestCommands.run(.add(15))
        return .result()
    }
}

struct SkipRestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Skip Rest"
    static let isDiscoverable: Bool = false
    func perform() async throws -> some IntentResult {
        await RestCommands.run(.skip)
        return .result()
    }
}
