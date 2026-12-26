import XCTest

final class FlowTests: ScreenTestCase {
    @MainActor func testFirstLaunchOwnRoutineToSummary() {
        launch(["-uitest"])
        setUpGym()
        tap(button("Make My Own Routine"))

        tap(button("Add Exercises"))
        for name in ["Barbell back squat", "Barbell bench press", "Barbell deadlift"] {
            tap(button(startingWith: name))
        }
        tap(button("Add 3 exercises"))
        tap(button("Start"))

        // A real weight, so there is something to build the next suggestion on.
        for _ in 0..<9 { tap(button("Weight (lb), more")) }
        logEverySet()
        tap(button("Finish Workout"))
        tap(app.buttons["confirmFinish"])

        expect(app.staticTexts["Workout Saved"], "the summary")
        expect(anything(containing: "What to Know"), "the notes for next time")
        tap(button("Done"))
        openTab("History")
        expect(anything(containing: "My routine"), "the workout in History")
    }

    @MainActor func testReadyMadeRoutine() {
        launch(["-uitest"])
        setUpGym()
        tap(button("Start From a Ready-Made Routine"))
        tap(button("Continue")) // style
        tap(button("Continue")) // time
        tap(button("Continue")) // experience
        tap(button("Skip")) // areas
        // Health questions: only "active lately" is a yes.
        for (index, answer) in ["No", "No", "Yes", "No", "No"].enumerated() {
            tap(app.segmentedControls.element(boundBy: index).buttons[answer])
        }
        tap(button("Continue"))
        tap(button("Use This Routine"))
        expect(button("Start Workout"), "the routine on Today")
    }

    @MainActor func testEditRoutine() {
        launch(["-demo"])
        openTab("Routines")
        tap(button("Options for Upper body"))
        tap(button("Edit"))
        tap(button("Add Exercises"))
        let search = app.searchFields["Search exercises"]
        tap(search)
        search.typeText("Barbell curl")
        tap(button(startingWith: "Barbell curl"))
        tap(button("Add 1 exercise"))
        expect(anything(containing: "Barbell curl"), "the added exercise")
        expect(anything(containing: "5 exercises"), "five exercises in the routine")
    }

    @MainActor func testRelaunchMidWorkoutKeepsSets() {
        launch(["-demo"])
        tap(button("Start Workout"))
        tap(button("Log Set"))
        let logged = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", ", logged")).firstMatch
        expect(logged, "a logged set")

        app.terminate()
        launch(["-uitest-keep"])
        tap(button("Resume Workout"))
        expect(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", ", logged")).firstMatch, "the logged set after relaunch")
    }

    /// With large text the timer sits in the scrolling list, so it has to be brought into view.
    @MainActor func testRestTimerIsInViewWithLargeText() {
        launch(["-demo", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"])
        tap(button("Start Workout"))
        tap(button("Log Set"))
        Thread.sleep(forTimeInterval: 1.5) // the scroll, well inside the few seconds Undo stays
        let skip = button("Skip rest")
        XCTAssertTrue(skip.exists && skip.isHittable, "The rest timer is out of view")
        XCTAssertLessThanOrEqual(skip.frame.maxY, button("Undo").frame.minY, "The rest timer is behind the pinned buttons")
    }

    @MainActor func testBackupSheetOpens() {
        launch(["-demo"])
        tap(button("Settings"))
        tap(button("Back Up to a File"))
        // The system's save screen. Its main button is named differently between iOS versions.
        let shown = button("Cancel").waitForExistence(timeout: 20) || button("Save").exists || button("Move").exists
        XCTAssertTrue(shown, "The save screen did not open")
    }

    @MainActor private func logEverySet() {
        for _ in 0..<40 {
            if button("Finish Workout").exists { return }
            let log = button("Log Set")
            if log.waitForExistence(timeout: 5) {
                log.tap()
                // The app ignores a second tap within half a second.
                Thread.sleep(forTimeInterval: 0.7)
            }
        }
        expect(button("Finish Workout"), "every set logged")
    }
}
