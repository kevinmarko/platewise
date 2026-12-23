@_exported import Foundation

public struct UNAuthorizationOptions: OptionSet, Sendable {
    public var rawValue: UInt; public init(rawValue: UInt) { fatalError() }
    public static var badge: UNAuthorizationOptions { fatalError() }
    public static var sound: UNAuthorizationOptions { fatalError() }
    public static var alert: UNAuthorizationOptions { fatalError() }
    public static var provisional: UNAuthorizationOptions { fatalError() }
}
public struct UNNotificationPresentationOptions: OptionSet, Sendable {
    public var rawValue: UInt; public init(rawValue: UInt) { fatalError() }
    public static var badge: Self { fatalError() }
    public static var sound: Self { fatalError() }
    public static var banner: Self { fatalError() }
    public static var list: Self { fatalError() }
}
public enum UNAuthorizationStatus: Int, Sendable { case notDetermined, denied, authorized, provisional, ephemeral }
public enum UNNotificationInterruptionLevel: UInt, Sendable { case passive, active, timeSensitive, critical }
open class UNNotificationSettings: NSObject, @unchecked Sendable { open var authorizationStatus: UNAuthorizationStatus { fatalError() } }
open class UNNotificationSound: NSObject, @unchecked Sendable { open class var `default`: UNNotificationSound { fatalError() } }
open class UNNotificationContent: NSObject, @unchecked Sendable {
    open var title: String { get { fatalError() } set {} }
    open var body: String { get { fatalError() } set {} }
    open var userInfo: [AnyHashable: Any] { get { fatalError() } set {} }
    open var categoryIdentifier: String { get { fatalError() } set {} }
}
open class UNMutableNotificationContent: UNNotificationContent, @unchecked Sendable {
    public override init() { fatalError() }
    open var subtitle: String { get { fatalError() } set {} }
    open var sound: UNNotificationSound? { get { fatalError() } set {} }
    open var badge: NSNumber? { get { fatalError() } set {} }
    open var threadIdentifier: String { get { fatalError() } set {} }
    open var interruptionLevel: UNNotificationInterruptionLevel { get { fatalError() } set {} }
    open var relevanceScore: Double { get { fatalError() } set {} }
}
open class UNNotificationTrigger: NSObject, @unchecked Sendable { open var repeats: Bool { fatalError() } }
open class UNTimeIntervalNotificationTrigger: UNNotificationTrigger, @unchecked Sendable { public init(timeInterval: TimeInterval, repeats: Bool) { fatalError() } }
open class UNCalendarNotificationTrigger: UNNotificationTrigger, @unchecked Sendable { public init(dateMatching dateComponents: DateComponents, repeats: Bool) { fatalError() } }
open class UNNotificationRequest: NSObject, @unchecked Sendable {
    public init(identifier: String, content: UNNotificationContent, trigger: UNNotificationTrigger?) { fatalError() }
    open var identifier: String { fatalError() }
    open var content: UNNotificationContent { fatalError() }
}
open class UNNotification: NSObject, @unchecked Sendable { open var request: UNNotificationRequest { fatalError() } }
open class UNNotificationResponse: NSObject, @unchecked Sendable { open var notification: UNNotification { fatalError() }; open var actionIdentifier: String { fatalError() } }
public protocol UNUserNotificationCenterDelegate: NSObjectProtocol {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void)
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void)
}
extension UNUserNotificationCenterDelegate {
    public func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { fatalError() }
    public func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {}
    public func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {}
    public func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {}
}
open class UNUserNotificationCenter: NSObject, @unchecked Sendable {
    open class func current() -> UNUserNotificationCenter { fatalError() }
    open weak var delegate: (any UNUserNotificationCenterDelegate)?
    open func requestAuthorization(options: UNAuthorizationOptions = []) async throws -> Bool { fatalError() }
    open func requestAuthorization(options: UNAuthorizationOptions = [], completionHandler: @escaping @Sendable (Bool, (any Error)?) -> Void) { fatalError() }
    open func add(_ request: UNNotificationRequest) async throws { fatalError() }
    open func add(_ request: UNNotificationRequest, withCompletionHandler completionHandler: (@Sendable ((any Error)?) -> Void)?) { fatalError() }
    open func notificationSettings() async -> UNNotificationSettings { fatalError() }
    open func getNotificationSettings(completionHandler: @escaping @Sendable (UNNotificationSettings) -> Void) { fatalError() }
    open func pendingNotificationRequests() async -> [UNNotificationRequest] { fatalError() }
    open func removePendingNotificationRequests(withIdentifiers identifiers: [String]) { fatalError() }
    open func removeAllPendingNotificationRequests() { fatalError() }
    open func removeDeliveredNotifications(withIdentifiers identifiers: [String]) { fatalError() }
    open func removeAllDeliveredNotifications() { fatalError() }
}
