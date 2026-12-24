import XCTest

/// Shared steps for the screen tests. Elements are found by what the person reads on screen.
class ScreenTestCase: XCTestCase {
    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor func launch(_ arguments: [String]) {
        app = XCUIApplication()
        app.launchArguments = arguments + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
    }

    @MainActor func button(_ label: String) -> XCUIElement {
        app.buttons[label].firstMatch
    }

    @MainActor func button(startingWith label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
    }

    @MainActor func anything(containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    @MainActor func expect(_ element: XCUIElement, _ what: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Missing: \(what)", file: file, line: line)
    }

    /// Waits for the element, scrolling up to it if needed, then taps it.
    @MainActor func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        _ = element.waitForExistence(timeout: 5)
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < 12 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(element.exists, "Missing: \(element)", file: file, line: line)
        element.tap()
    }

    /// Scrolls down to the element. When it is not there the test is marked as failed and carries on.
    @MainActor func reach(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        _ = element.waitForExistence(timeout: 5)
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < 20 {
            // A hard swipe can carry a row right past the screen. Once it is above, come back down gently.
            if element.exists && element.frame.maxY < app.frame.midY { app.swipeDown(velocity: .slow) } else { app.swipeUp() }
            swipes += 1
        }
        if element.exists && element.isHittable { return true }
        XCTFail("Missing: \(element)", file: file, line: line)
        return false
    }

    /// `reach`, then tap.
    @MainActor func press(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        guard reach(element, file: file, line: line) else { return false }
        element.tap()
        return true
    }

    /// Onboarding steps 1 and 2.
    @MainActor func setUpGym() {
        tap(button("Continue"))
        tap(button(startingWith: "Full gym"))
        tap(button("Continue"))
    }

    @MainActor func openTab(_ name: String) {
        tap(app.tabBars.buttons[name])
    }

    @MainActor func attach(_ name: String) {
        // Let pushes and sheets settle.
        Thread.sleep(forTimeInterval: 0.8)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
