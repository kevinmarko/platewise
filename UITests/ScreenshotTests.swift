import XCTest

/// Visits every main screen with demo data and keeps a picture of each.
final class ScreenshotTests: ScreenTestCase {
    private static let largeText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]

    override func tearDown() {
        MainActor.assumeIsolated { XCUIDevice.shared.appearance = .light }
        super.tearDown()
    }

    @MainActor func testLight() {
        XCUIDevice.shared.appearance = .light
        walk("light", [])
    }

    @MainActor func testDark() {
        XCUIDevice.shared.appearance = .dark
        walk("dark", [])
    }

    @MainActor func testLargeText() {
        XCUIDevice.shared.appearance = .light
        walk("large-text", Self.largeText)
    }

    @MainActor private func walk(_ style: String, _ extra: [String]) {
        launch(["-uitest"] + extra)
        expect(button("Continue"), "onboarding")
        attach("\(style)-01-welcome")
        tap(button("Continue"))
        attach("\(style)-02-equipment")
        tap(button(startingWith: "Full gym"))
        tap(button("Continue"))
        attach("\(style)-03-start")
        app.terminate()

        launch(["-demo"] + extra)
        expect(button("Start workout"), "Today")
        attach("\(style)-04-today")

        openTab("Routines")
        attach("\(style)-05-routines")
        tap(button("Options for Upper body"))
        tap(button("Edit"))
        attach("\(style)-06-routine-editor")
        tap(button("Add exercises"))
        attach("\(style)-07-exercise-picker")
        tap(button("Cancel"))

        openTab("History")
        attach("\(style)-08-history")
        tap(button(startingWith: "Lower body"))
        attach("\(style)-09-workout-detail")

        openTab("Progress")
        attach("\(style)-10-progress")
        app.swipeUp()
        attach("\(style)-11-progress-more")

        openTab("Today")
        tap(button("Settings"))
        attach("\(style)-12-settings")
        app.swipeUp()
        attach("\(style)-13-settings-more")
        tap(app.navigationBars.buttons.element(boundBy: 0))

        tap(button("Start workout"))
        expect(button("Log set"), "the workout screen")
        attach("\(style)-14-workout")
        tap(button("Log set"))
        attach("\(style)-15-workout-resting")
        tap(button("Finish"))
        attach("\(style)-16-finish")
        tap(app.buttons["confirmFinish"])
        expect(app.staticTexts["Workout saved"], "the summary")
        attach("\(style)-17-summary")
    }
}
