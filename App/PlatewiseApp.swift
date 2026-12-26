import SwiftUI
import PlatewiseKit

enum AppTab: Hashable { case today, routines, explore, history, progress }
/// Where the lifter is. Screens change it to move around.
@MainActor @Observable final class Router {
    var tab: AppTab = .today
    var showWorkout = false
    /// Opens this routine's editor when the Routines tab appears.
    var openRoutine: String?
}

@main
struct PlatewiseApp: App {
    @State private var model: AppModel
    @State private var router: Router
    @State private var services: PhoneServices
    @AppStorage(Appearance.key) private var appearance: Appearance = .dark

    init() {
        let model = LaunchModel.make() // AppModel(), or test data in Debug
        _model = State(initialValue: model)
        _services = State(initialValue: PhoneServices(model: model))
        let router = Router()
        _router = State(initialValue: router)
        IntentsBridge.connect(model: model, router: router)
    }
    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(router)
                .environment(services)
                .preferredColorScheme(LaunchModel.scheme ?? appearance.scheme)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let accent = model.profile?.accent ?? .lime
        Group { if model.profile == nil { OnboardingView() } else { MainTabs() } }
            .environment(\.plateAccent, accent)
            .tint(Theme.ink(accent, dark: scheme == .dark))
            .modifier(SaveErrorAlert())
            .modifier(DeepLinks())
    }
}

/// Also used by the workout screen: an alert behind a full-screen cover would never show.
struct SaveErrorAlert: ViewModifier {
    @Environment(AppModel.self) private var model
    func body(content: Content) -> some View {
        content.alert("Not saved", isPresented: Binding(get: { model.saveError != nil }, set: { if !$0 { model.saveError = nil } })) {
            Button("OK") { model.saveError = nil }
        } message: { Text(model.saveError ?? "") }
    }
}

struct MainTabs: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.tab) {
            TodayView().modifier(WorkoutBar()).tabItem { Label("Today", systemImage: "dumbbell") }.tag(AppTab.today)
            RoutinesView().modifier(WorkoutBar()).tabItem { Label("Routines", systemImage: "list.bullet.rectangle") }.tag(AppTab.routines)
            ExploreView().modifier(WorkoutBar()).tabItem { Label("Explore", systemImage: "square.grid.2x2") }.tag(AppTab.explore)
            HistoryView().modifier(WorkoutBar()).tabItem { Label("History", systemImage: "calendar") }.tag(AppTab.history)
            ProgressScreen().modifier(WorkoutBar()).tabItem { Label("Progress", systemImage: "chart.line.uptrend.xyaxis") }.tag(AppTab.progress)
        }
        .fullScreenCover(isPresented: $router.showWorkout) { WorkoutView() }
    }
}
