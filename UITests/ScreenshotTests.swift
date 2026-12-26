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

    // Screens added since the redesign, in light and large text. Dark is left out to keep the run short.
    // Each group is its own test so a retry repeats only that group.
    @MainActor func testNewSettingsLight() { newSettings("light", []) }
    @MainActor func testNewSettingsLargeText() { newSettings("large-text", Self.largeText) }
    @MainActor func testNewHistoryLight() { newHistory("light", []) }
    @MainActor func testNewHistoryLargeText() { newHistory("large-text", Self.largeText) }
    @MainActor func testNewWorkoutLight() { newWorkout("light", []) }
    @MainActor func testNewWorkoutLargeText() { newWorkout("large-text", Self.largeText) }
    @MainActor func testNewProgressLight() { newProgress("light", []) }
    @MainActor func testNewProgressLargeText() { newProgress("large-text", Self.largeText) }

    // In all of these a missing element ends only its own part.
    @MainActor private func newSettings(_ style: String, _ extra: [String]) {
        continueAfterFailure = true
        trainingDays(style, extra)
        heartZones(style, extra)
    }

    @MainActor private func newHistory(_ style: String, _ extra: [String]) {
        continueAfterFailure = true
        pastWorkout(style, extra)
    }

    @MainActor private func newWorkout(_ style: String, _ extra: [String]) {
        continueAfterFailure = true
        stretches(style, extra)
        finishSummary(style, extra)
        cardio(style, extra)
    }

    @MainActor private func newProgress(_ style: String, _ extra: [String]) {
        continueAfterFailure = true
        recovery(style, extra)
        lookBack(style, extra)
    }

    @MainActor private func recovery(_ style: String, _ extra: [String]) {
        launch(["-demo"] + extra)
        openTab("Progress")
        guard press(button(startingWith: "Muscle Recovery")) else { return }
        attach("\(style)-30-recovery")
        app.swipeUp()
        attach("\(style)-30b-recovery-more")
    }

    @MainActor private func trainingDays(_ style: String, _ extra: [String]) {
        launch(["-demo"] + extra)
        // The line on Today about the next training day.
        if reach(anything(containing: "raining day")) { attach("\(style)-31-today-training-day") }
        launch(["-demo"] + extra)
        guard press(button("Settings")), press(button(startingWith: "Training Days")) else { return }
        // The reminder switch is left alone: it would ask for permission.
        attach("\(style)-31b-training-days")
        app.swipeUp()
        attach("\(style)-31c-training-days-reminder")
    }

    @MainActor private func heartZones(_ style: String, _ extra: [String]) {
        launch(["-demo"] + extra)
        guard press(button("Settings")) else { return }
        // The zone rows are plain text, which XCTest never counts as tappable even in plain view. So stop at
        // the picker above them, swiping gently because the list forgets rows that are off screen.
        let picker = button(startingWith: "Maximum Heart Rate")
        for _ in 0..<40 where !(picker.exists && picker.isHittable) { app.swipeUp(velocity: .slow) }
        guard reach(picker) else { return }
        attach("\(style)-32-heart-zone-settings")
        app.swipeUp(velocity: .slow)
        attach("\(style)-32b-heart-zone-settings-more")
        app.swipeUp(velocity: .slow)
        attach("\(style)-32c-heart-zone-settings-end")
    }

    @MainActor private func pastWorkout(_ style: String, _ extra: [String]) {
        launch(["-demo"] + extra)
        openTab("History")
        guard press(button(startingWith: "Lower body")) else { return }
        if press(anything(containing: "Compared With Last Time")) {
            attach("\(style)-33-workout-comparison")
            app.swipeUp()
            attach("\(style)-33b-workout-comparison-more")
        }
        if reach(anything(containing: "Zone 1, very light")) { attach("\(style)-33c-workout-heart-zones") }
        // The toolbar button stays put however far the list has been scrolled.
        guard press(button("Share Workout")) else { return }
        shareCard("\(style)-34-share-card")
    }

    @MainActor private func stretches(_ style: String, _ extra: [String]) {
        launch(["-demo"] + extra)
        guard press(button("Warm Up")) else { return }
        attach("\(style)-35-stretch-chooser")
        guard press(button("Start")) else { return }
        attach("\(style)-36-stretch-timer")
        app.swipeUp()
        attach("\(style)-36b-stretch-timer-more")
    }

    @MainActor private func finishSummary(_ style: String, _ extra: [String]) {
        guard finishAWorkout(extra) else { return }
        attach("\(style)-37-finish-summary")
        app.swipeUp()
        attach("\(style)-37b-finish-summary-more")

        // Starting over is simpler than scrolling back to the buttons at the top.
        guard finishAWorkout(extra) else { return }
        if press(button("Share This Workout")) {
            shareCard("\(style)-38-summary-share-card")
            _ = press(button("Close"))
        }
        if press(button("Cool Down")) { attach("\(style)-39-cool-down") }
    }

    /// Monthly summary, routine progress, body measurements, places and the Apple Health switch.
    @MainActor private func lookBack(_ style: String, _ extra: [String]) {
        launch(["-demo"] + extra)
        openTab("Progress")
        if press(button(startingWith: "Monthly Summary")) {
            attach("\(style)-40-monthly-summary")
            app.swipeUp()
            attach("\(style)-40b-monthly-summary-more")
            back()
        }
        if press(button(startingWith: "Routine Progress")) {
            attach("\(style)-41-routine-progress")
            app.swipeUp()
            attach("\(style)-41b-routine-progress-more")
            back()
        }
        if press(button("Body Measurements")) {
            attach("\(style)-42-measurements")
            if press(button(startingWith: "Waist")) {
                attach("\(style)-42b-waist")
                app.swipeUp()
                attach("\(style)-42c-waist-history")
            }
        }
        openTab("Today")
        guard press(button("Settings")), reach(button(startingWith: "Home")) else { return }
        attach("\(style)-43-places")
        button(startingWith: "Home").tap()
        attach("\(style)-43b-place")
        app.swipeUp()
        attach("\(style)-43c-place-weights")
        back()
        // Only pictured: tapping the button would ask for permission.
        if reach(button("Show Apple Health Workouts")) { attach("\(style)-44-health-workouts-setting") }
    }

    @MainActor private func cardio(_ style: String, _ extra: [String]) {
        launch(["-demo"] + extra)
        guard press(button("Start an Empty Workout")), press(button("Add Exercise")), press(button("Cardio")) else { return }
        attach("\(style)-45-cardio-picker")
        guard press(button(startingWith: "Treadmill run")), press(button(startingWith: "Add 1")) else { return }
        attach("\(style)-46-cardio-set")
        guard press(button("Start Stopwatch")) else { return }
        attach("\(style)-47-cardio-stopwatch")
    }

    @MainActor private func back() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
    }

    /// Logs the warm-ups and one working set, so there is something to compare and share, then finishes.
    @MainActor private func finishAWorkout(_ extra: [String]) -> Bool {
        launch(["-demo"] + extra)
        guard press(button("Start Workout")) else { return false }
        for _ in 0..<4 {
            guard press(button("Log Set")) else { return false }
            // The app ignores a second tap within half a second.
            Thread.sleep(forTimeInterval: 0.7)
        }
        return press(button("Finish")) && press(app.buttons["confirmFinish"]) && reach(app.staticTexts["Workout Saved"])
    }

    /// The preview is drawn after the sheet opens. The button under it shows that it is there.
    @MainActor private func shareCard(_ name: String) {
        _ = reach(button("Share Picture"))
        attach(name)
    }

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
        tap(button("Next step"))
        attach("\(style)-23b-exercise-step")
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
        tap(button(startingWith: "Barbell"))
        attach("\(style)-07a-set-up-exercise")
        app.navigationBars.buttons.firstMatch.tap()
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
