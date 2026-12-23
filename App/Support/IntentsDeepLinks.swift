import PlatewiseKit
import SwiftUI

/// Widget taps. A link only moves around: it never starts, changes or deletes anything.
struct DeepLinks: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router

    func body(content: Content) -> some View {
        content.onOpenURL { url in open(url) }
    }
    private func open(_ url: URL) {
        guard model.profile != nil, let link = DeepLink(url) else { return }
        switch link {
        case .today:
            show(.today)
        case .workout:
            router.tab = .today
            router.showWorkout = model.active != nil
        case .routine(let id):
            guard model.routine(id) != nil else { show(.today); return }
            router.openRoutine = id
            show(.routines)
        }
    }
    private func show(_ tab: AppTab) {
        router.showWorkout = false
        router.tab = tab
    }
}
