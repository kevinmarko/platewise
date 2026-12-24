// Stand-in for the parts of XCTest and XCUIAutomation that UITests/ uses, for tools/check.sh only.
@_exported import Foundation

open class XCTestCase: NSObject {
    public var continueAfterFailure: Bool = true
    open func setUp() {}
    open func setUpWithError() throws {}
    open func tearDown() {}
    public func add(_ attachment: XCTAttachment) {}
}
public func XCTFail(_ message: String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertTrue(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}

@MainActor public class XCUIElementQuery: NSObject {
    public var firstMatch: XCUIElement { fatalError() }
    public var buttons: XCUIElementQuery { fatalError() }
    public var count: Int { 0 }
    public subscript(identifier: String) -> XCUIElement { fatalError() }
    public func element(boundBy index: Int) -> XCUIElement { fatalError() }
    public func matching(_ predicate: NSPredicate) -> XCUIElementQuery { fatalError() }
}
public struct XCUIGestureVelocity: Sendable { public static let slow = XCUIGestureVelocity(), fast = XCUIGestureVelocity(), `default` = XCUIGestureVelocity() }

@MainActor public class XCUIElement: NSObject {
    public enum ElementType: UInt { case any = 0 }
    public var exists: Bool { false }
    public var firstMatch: XCUIElement { fatalError() }
    public var isHittable: Bool { false }
    public var buttons: XCUIElementQuery { fatalError() }
    public var staticTexts: XCUIElementQuery { fatalError() }
    public var searchFields: XCUIElementQuery { fatalError() }
    public var textViews: XCUIElementQuery { fatalError() }
    public var segmentedControls: XCUIElementQuery { fatalError() }
    public var tabBars: XCUIElementQuery { fatalError() }
    public var navigationBars: XCUIElementQuery { fatalError() }
    public func descendants(matching type: ElementType) -> XCUIElementQuery { fatalError() }
    public func waitForExistence(timeout: TimeInterval) -> Bool { false }
    public func tap() {}
    public func typeText(_ text: String) {}
    public func swipeUp() {}
    public func swipeDown(velocity: XCUIGestureVelocity) {}
    public var frame: CGRect { fatalError() }
}
@MainActor public final class XCUIApplication: XCUIElement {
    public override init() { super.init() }
    public var launchArguments: [String] = []
    public func launch() {}
    public func terminate() {}
    public func screenshot() -> XCUIScreenshot { fatalError() }
}
public final class XCUIScreenshot: NSObject {}
public final class XCTAttachment: NSObject {
    public enum Lifetime: Int { case deleteOnSuccess, keepAlways }
    public var name: String?
    public var lifetime: Lifetime = .deleteOnSuccess
    public init(screenshot: XCUIScreenshot) {}
}
@MainActor public final class XCUIDevice: NSObject {
    public enum Appearance: Int { case unspecified, light, dark }
    public static var shared: XCUIDevice { fatalError() }
    public var appearance: Appearance = .unspecified
}
// Linux Foundation lacks predicate strings; Apple's takes `_ args: CVarArg...`.
extension NSPredicate {
    public convenience init(format: String, _ argument: String) { self.init(block: { _, _ in true }) }
}
