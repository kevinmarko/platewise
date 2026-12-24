import Foundation
import PlatewiseKit
import SwiftUI

/// The app's model. In Debug builds the screen tests can ask for throwaway storage with launch arguments:
/// `-uitest` empty, `-demo` filled with made-up history, `-uitest-keep` whatever the last test launch left.
enum LaunchModel {
    /// `-dark` forces dark mode: the simulator's own switch does not reach the app under test.
    static var scheme: ColorScheme? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-dark") { return .dark }
        // The other screen tests picture light mode, whatever the app's own setting.
        if arguments.contains("-uitest") || arguments.contains("-demo") || arguments.contains("-uitest-keep") { return .light }
        #endif
        return nil
    }
    @MainActor static func make() -> AppModel {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        let demo = arguments.contains("-demo")
        let keep = arguments.contains("-uitest-keep")
        if demo || keep || arguments.contains("-uitest") {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("PlatewiseUITest")
            if !keep { try? FileManager.default.removeItem(at: root) }
            let model = AppModel(storage: Storage(root: root))
            if demo { DemoData.seed(model) }
            // The system's notification question would cover the screen under test.
            WorkoutMemory.shared.askedForAlerts = true
            return model
        }
        #endif
        return AppModel()
    }
}
