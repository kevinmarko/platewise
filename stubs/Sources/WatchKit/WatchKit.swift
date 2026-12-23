@_exported import FoundationShim
#if WATCH_STUB
@_exported import UIKit
import SwiftUI
import HealthKit

public enum WKHapticType: Int, Sendable { case notification, directionUp, directionDown, success, failure, retry, start, stop, click, navigationGenericManeuver, navigationLeftTurn, navigationRightTurn, underwaterDepthPrompt }
open class WKInterfaceDevice: NSObject {
    open class func current() -> WKInterfaceDevice { fatalError() }
    open func play(_ type: WKHapticType) { fatalError() }
    open func enableWaterLock() { fatalError() }
    open var screenBounds: CGRect { fatalError() }
    open var systemVersion: String { fatalError() }
    open var name: String { fatalError() }
}
public enum WKExtendedRuntimeSessionState: Int, Sendable { case notStarted, scheduled, running, invalid }
public enum WKExtendedRuntimeSessionInvalidationReason: Int, Sendable { case error = -1, none, sessionInProgress, expired, resignedFrontmost, suppressedBySystem }
public protocol WKExtendedRuntimeSessionDelegate: NSObjectProtocol {
    func extendedRuntimeSession(_ extendedRuntimeSession: WKExtendedRuntimeSession, didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason, error: (any Error)?)
    func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession)
    func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession)
}
open class WKExtendedRuntimeSession: NSObject, @unchecked Sendable {
    public override init() { fatalError() }
    open weak var delegate: (any WKExtendedRuntimeSessionDelegate)?
    open var state: WKExtendedRuntimeSessionState { fatalError() }
    open var expirationDate: Date? { fatalError() }
    open func start() { fatalError() }
    open func start(at startDate: Date) { fatalError() }
    open func invalidate() { fatalError() }
    open func notifyUser(hapticType: WKHapticType, repeatHandler: ((UnsafeMutablePointer<WKHapticType>) -> TimeInterval)? = nil) { fatalError() }
}
open class WKRefreshBackgroundTask: NSObject { open func setTaskCompletedWithSnapshot(_ restoreDefaultState: Bool) { fatalError() } }
@MainActor public protocol WKApplicationDelegate: NSObjectProtocol {
    func applicationDidFinishLaunching()
    func applicationDidBecomeActive()
    func applicationWillResignActive()
    func handle(_ workoutConfiguration: HKWorkoutConfiguration)
    func handleActiveWorkoutRecovery()
    func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>)
}
extension WKApplicationDelegate {
    public func applicationDidFinishLaunching() {}
    public func applicationDidBecomeActive() {}
    public func applicationWillResignActive() {}
    public func handle(_ workoutConfiguration: HKWorkoutConfiguration) {}
    public func handleActiveWorkoutRecovery() {}
    public func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {}
}
@MainActor open class WKApplication: NSObject {
    public static func shared() -> WKApplication { fatalError() }
}
@MainActor @propertyWrapper public struct WKApplicationDelegateAdaptor<DelegateType: NSObject & WKApplicationDelegate>: DynamicProperty {
    public var wrappedValue: DelegateType { fatalError() }
    public init(_ delegateType: DelegateType.Type = DelegateType.self) { fatalError() }
}
#endif
