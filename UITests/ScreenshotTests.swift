import XCTest

/// Visits every main screen with demo data and keeps a picture of each.
final class ScreenshotTests: ScreenTestCase {
    private static let largeText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]

    @MainActor func testLight() {
        walk("light", [])
    }

    @MainActor func testDark() {
        walk("dark", ["-dark"])
    }

    @MainActor func testLargeText() {
        walk("large-text", Self.largeText)
    }

    @MainActor func testMoreScreensLight() { more("light", []) }
    @MainActor func testMoreScreensDark() { more("dark", ["-dark"]) }

    /// Screens behind menus and links.
    @MainActor private func more(_ style: String, _ extra: [String]) {
        launch(["-demo"] + extra)
        openTab("Routines")
        tap(button("New Routine"))
        tap(button("Type or Paste a Routine"))
        let box = app.textViews.firstMatch
        expect(box, "the text box")
        box.tap()
        box.typeText("Push day\nBench press 4x6-8 rest 3 min\nDB shoulder press 3x10\nLateral raise 3x15\nFlurble 3x10")
        Thread.sleep(forTimeInterval: 1.5)
        attach("\(style)-20-paste-routine")
        app.swipeUp()
        attach("\(style)-21-paste-preview")
        app.terminate()

        launch(["-demo"] + extra)
        openTab("Routines")
        tap(button("Exercise Library"))
        attach("\(style)-22-library")
        tap(button(startingWith: "Barbell back squat"))
        attach("\(style)-23-exercise")
        app.swipeUp()
        attach("\(style)-24-exercise-more")

        openTab("Progress")
        for n in 25...27 {
            for _ in 0..<3 { app.swipeUp() }
            attach("\(style)-\(n)-progress")
        }
        openTab("Today")
        tap(button("Settings"))
        tap(button(startingWith: "Weight Suggestions"))
        attach("\(style)-28-suggestions")
        app.terminate()

        launch(["-demo"] + extra)
        openTab("Explore")
        tap(button("Build Muscle"))
        attach("\(style)-29-idea-list")
        tap(button(startingWith: "Upper and Lower"))
        attach("\(style)-30-idea")
        app.swipeUp()
        attach("\(style)-31-idea-workouts")
        tap(button("Add Routine"))
        expect(button("Continue"), "the health check")
        attach("\(style)-32-idea-health")
        for (i, answer) in ["No", "No", "Yes", "No", "No"].enumerated() {
            // The fifth question starts under the Continue button, where a tap would miss it.
            if i == 4 { app.swipeUp() }
            tap(app.segmentedControls.element(boundBy: i).buttons[answer])
        }
        tap(button("Continue"))
        expect(app.navigationBars["Edit Routine"], "the new routine")
        attach("\(style)-33-idea-added")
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
        expect(button("Start Workout"), "Today")
        attach("\(style)-04-today")

        openTab("Routines")
        attach("\(style)-05-routines")
        tap(button("Options for Upper body"))
        tap(button("Edit"))
        attach("\(style)-06-routine-editor")
        tap(button("Add Exercises"))
        attach("\(style)-07-exercise-picker")
        tap(button("Cancel"))

        openTab("Explore")
        attach("\(style)-07b-explore")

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

        tap(button("Start Workout"))
        expect(button("Log Set"), "the workout screen")
        attach("\(style)-14-workout")
        tap(button("Log Set"))
        attach("\(style)-15-workout-resting")
        tap(button("Finish"))
        attach("\(style)-16-finish")
        tap(app.buttons["confirmFinish"])
        expect(app.staticTexts["Workout Saved"], "the summary")
        attach("\(style)-17-summary")
    }
}
