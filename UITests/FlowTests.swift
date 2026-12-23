import XCTest

final class FlowTests: ScreenTestCase {
    @MainActor func testFirstLaunchOwnRoutineToSummary() {
        launch(["-uitest"])
        setUpGym()
        tap(button("Make my own routine"))

        tap(button("Add exercises"))
        for name in ["Barbell back squat", "Barbell bench press", "Barbell deadlift"] {
            tap(button(startingWith: name))
        }
        tap(button("Add 3 exercises"))
        tap(button("Start"))

        // A real weight, so there is something to build the next suggestion on.
        for _ in 0..<9 { tap(button("Weight (lb), more")) }
        logEverySet()
        tap(button("Finish workout"))
        tap(app.buttons["confirmFinish"])

        expect(app.staticTexts["Workout saved"], "the summary")
        expect(anything(containing: "What to know"), "the notes for next time")
        tap(button("Done"))
        openTab("History")
        expect(anything(containing: "My routine"), "the workout in History")
    }

    @MainActor func testReadyMadeRoutine() {
        launch(["-uitest"])
        setUpGym()
        tap(button("Start from a ready-made routine"))
        tap(button("Continue")) // style
        tap(button("Continue")) // time
        tap(button("Continue")) // experience
        tap(button("Skip")) // areas
        // Health questions: only "active lately" is a yes.
        for (index, answer) in ["No", "No", "Yes", "No", "No"].enumerated() {
            tap(app.segmentedControls.element(boundBy: index).buttons[answer])
        }
        tap(button("Continue"))
        tap(button("Use this routine"))
        expect(button("Start workout"), "the routine on Today")
    }

    @MainActor func testEditRoutine() {
        launch(["-demo"])
        openTab("Routines")
        tap(button("Options for Upper body"))
        tap(button("Edit"))
        tap(button("Add exercises"))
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
        tap(button("Start workout"))
        tap(button("Log set"))
        let logged = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", ", logged")).firstMatch
        expect(logged, "a logged set")

        app.terminate()
        launch(["-uitest-keep"])
        tap(button("Resume workout"))
        expect(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", ", logged")).firstMatch, "the logged set after relaunch")
    }

    @MainActor func testBackupSheetOpens() {
        launch(["-demo"])
        tap(button("Settings"))
        tap(button("Back up to a file"))
        // The system's save screen. Its main button is named differently between iOS versions.
        let shown = button("Cancel").waitForExistence(timeout: 20) || button("Save").exists || button("Move").exists
        XCTAssertTrue(shown, "The save screen did not open")
    }

    @MainActor private func logEverySet() {
        for _ in 0..<40 {
            if button("Finish workout").exists { return }
            let log = button("Log set")
            if log.waitForExistence(timeout: 5) {
                log.tap()
                // The app ignores a second tap within half a second.
                Thread.sleep(forTimeInterval: 0.7)
            }
        }
        expect(button("Finish workout"), "every set logged")
    }
}
