@_exported import Foundation
@_exported import CoreGraphics

open class UIColor: NSObject, @unchecked Sendable {
    public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) { fatalError() }
    public init(white: CGFloat, alpha: CGFloat) { fatalError() }
    public init(hue: CGFloat, saturation: CGFloat, brightness: CGFloat, alpha: CGFloat) { fatalError() }
    public convenience init?(named name: String) { fatalError() }
    public init(cgColor: CGColor) { fatalError() }
    open var cgColor: CGColor { fatalError() }
    open func withAlphaComponent(_ alpha: CGFloat) -> UIColor { fatalError() }
    @discardableResult open func getRed(_ red: UnsafeMutablePointer<CGFloat>?, green: UnsafeMutablePointer<CGFloat>?, blue: UnsafeMutablePointer<CGFloat>?, alpha: UnsafeMutablePointer<CGFloat>?) -> Bool { fatalError() }
    open class var black: UIColor { fatalError() }
    open class var white: UIColor { fatalError() }
    open class var clear: UIColor { fatalError() }
    open class var red: UIColor { fatalError() }
    open class var green: UIColor { fatalError() }
    open class var blue: UIColor { fatalError() }
    open class var yellow: UIColor { fatalError() }
    open class var orange: UIColor { fatalError() }
    open class var gray: UIColor { fatalError() }
    open class var systemRed: UIColor { fatalError() }
    open class var systemGreen: UIColor { fatalError() }
    open class var systemBlue: UIColor { fatalError() }
    open class var systemOrange: UIColor { fatalError() }
    open class var systemYellow: UIColor { fatalError() }
    open class var systemGray: UIColor { fatalError() }
}
open class UIImage: NSObject, @unchecked Sendable {
    public init?(systemName name: String) { fatalError() }
    public init?(named name: String) { fatalError() }
    public init?(data: Data) { fatalError() }
    open var size: CGSize { fatalError() }
    open func pngData() -> Data? { fatalError() }
}
open class UIFont: NSObject, @unchecked Sendable {
    public struct Weight: Hashable, Sendable {
        public static let ultraLight = Weight(), thin = Weight(), light = Weight(), regular = Weight(), medium = Weight(), semibold = Weight(), bold = Weight(), heavy = Weight(), black = Weight()
    }
    public struct Width: Hashable, Sendable {
        public static let compressed = Width(), condensed = Width(), standard = Width(), expanded = Width()
    }
    public struct TextStyle: Hashable, Sendable {
        public static let largeTitle = TextStyle(), title1 = TextStyle(), title2 = TextStyle(), title3 = TextStyle(), headline = TextStyle(), subheadline = TextStyle(), body = TextStyle(), callout = TextStyle(), footnote = TextStyle(), caption1 = TextStyle(), caption2 = TextStyle()
    }
    open class func preferredFont(forTextStyle style: UIFont.TextStyle) -> UIFont { fatalError() }
    open class func systemFont(ofSize fontSize: CGFloat) -> UIFont { fatalError() }
    open class func systemFont(ofSize fontSize: CGFloat, weight: UIFont.Weight) -> UIFont { fatalError() }
    open class func systemFont(ofSize fontSize: CGFloat, weight: UIFont.Weight, width: UIFont.Width) -> UIFont { fatalError() }
    open class func monospacedDigitSystemFont(ofSize fontSize: CGFloat, weight: UIFont.Weight) -> UIFont { fatalError() }
    open var pointSize: CGFloat { fatalError() }
}

#if !WATCH_STUB
public enum UIUserInterfaceStyle: Int, Sendable { case unspecified, light, dark }
public enum UIUserInterfaceIdiom: Int, Sendable { case unspecified = -1, phone, pad, tv, carPlay, mac, vision }
public enum UIAccessibilityContrast: Int, Sendable { case unspecified = -1, normal, high }
public final class UITraitCollection: NSObject, @unchecked Sendable {
    public var userInterfaceStyle: UIUserInterfaceStyle { fatalError() }
    public var accessibilityContrast: UIAccessibilityContrast { fatalError() }
}
extension UIColor {
    public convenience init(dynamicProvider: @escaping @Sendable (UITraitCollection) -> UIColor) { self.init(white: 0, alpha: 0) }
    public func resolvedColor(with traitCollection: UITraitCollection) -> UIColor { fatalError() }
    public class var label: UIColor { fatalError() }
    public class var secondaryLabel: UIColor { fatalError() }
    public class var tertiaryLabel: UIColor { fatalError() }
    public class var quaternaryLabel: UIColor { fatalError() }
    public class var placeholderText: UIColor { fatalError() }
    public class var systemBackground: UIColor { fatalError() }
    public class var secondarySystemBackground: UIColor { fatalError() }
    public class var tertiarySystemBackground: UIColor { fatalError() }
    public class var systemGroupedBackground: UIColor { fatalError() }
    public class var secondarySystemGroupedBackground: UIColor { fatalError() }
    public class var tertiarySystemGroupedBackground: UIColor { fatalError() }
    public class var separator: UIColor { fatalError() }
    public class var opaqueSeparator: UIColor { fatalError() }
    public class var systemFill: UIColor { fatalError() }
    public class var secondarySystemFill: UIColor { fatalError() }
    public class var tertiarySystemFill: UIColor { fatalError() }
    public class var quaternarySystemFill: UIColor { fatalError() }
    public class var systemGray2: UIColor { fatalError() }
    public class var systemGray3: UIColor { fatalError() }
    public class var systemGray4: UIColor { fatalError() }
    public class var systemGray5: UIColor { fatalError() }
    public class var systemGray6: UIColor { fatalError() }
}
public struct UIBackgroundTaskIdentifier: RawRepresentable, Hashable, Sendable { public var rawValue: Int; public init(rawValue: Int) { fatalError() }; public static let invalid = UIBackgroundTaskIdentifier(rawValue: 0) }
@MainActor open class UIApplication: NSObject {
    public static var shared: UIApplication { fatalError() }
    public var isIdleTimerDisabled: Bool { get { fatalError() } set {} }
    public nonisolated static var openSettingsURLString: String { fatalError() }
    public nonisolated static var openNotificationSettingsURLString: String { fatalError() }
    public struct OpenExternalURLOptionsKey: Hashable, Sendable {}
    public func open(_ url: URL, options: [UIApplication.OpenExternalURLOptionsKey: Any] = [:], completionHandler completion: (@MainActor @Sendable (Bool) -> Void)? = nil) { fatalError() }
    @discardableResult public func open(_ url: URL, options: [UIApplication.OpenExternalURLOptionsKey: Any] = [:]) async -> Bool { fatalError() }
    public func canOpenURL(_ url: URL) -> Bool { fatalError() }
    public enum State: Int, Sendable { case active, inactive, background }
    public var applicationState: State { fatalError() }
    public func beginBackgroundTask(withName taskName: String?, expirationHandler handler: (@MainActor @Sendable () -> Void)? = nil) -> UIBackgroundTaskIdentifier { fatalError() }
    public nonisolated func endBackgroundTask(_ identifier: UIBackgroundTaskIdentifier) { fatalError() }
    public nonisolated static var didBecomeActiveNotification: NSNotification.Name { fatalError() }
    public nonisolated static var willResignActiveNotification: NSNotification.Name { fatalError() }
    public nonisolated static var didEnterBackgroundNotification: NSNotification.Name { fatalError() }
    public nonisolated static var willEnterForegroundNotification: NSNotification.Name { fatalError() }
    public struct LaunchOptionsKey: Hashable, Sendable {}
}
@MainActor public protocol UIApplicationDelegate: NSObjectProtocol {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool
}
extension UIApplicationDelegate {
    public func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool { fatalError() }
}
@MainActor open class UIDevice: NSObject {
    public static var current: UIDevice { fatalError() }
    public var name: String { fatalError() }
    public var model: String { fatalError() }
    public var systemName: String { fatalError() }
    public var systemVersion: String { fatalError() }
    public var userInterfaceIdiom: UIUserInterfaceIdiom { fatalError() }
}
@MainActor open class UIFeedbackGenerator: NSObject {
    public override init() { fatalError() }
    open func prepare() { fatalError() }
}
@MainActor open class UINotificationFeedbackGenerator: UIFeedbackGenerator {
    public enum FeedbackType: Int, Sendable { case success, warning, error }
    open func notificationOccurred(_ notificationType: FeedbackType) { fatalError() }
}
@MainActor open class UIImpactFeedbackGenerator: UIFeedbackGenerator {
    public enum FeedbackStyle: Int, Sendable { case light, medium, heavy, soft, rigid }
    public convenience init(style: FeedbackStyle) { self.init() }
    open func impactOccurred() { fatalError() }
    open func impactOccurred(intensity: CGFloat) { fatalError() }
}
@MainActor open class UISelectionFeedbackGenerator: UIFeedbackGenerator { open func selectionChanged() { fatalError() } }
@MainActor public struct UIAccessibility {
    public struct Notification: Sendable { public static var announcement: Notification { fatalError() }; public static var layoutChanged: Notification { fatalError() }; public static var screenChanged: Notification { fatalError() } }
    public static func post(notification: Notification, argument: Any?) { fatalError() }
    public static var isReduceMotionEnabled: Bool { fatalError() }
    public static var isVoiceOverRunning: Bool { fatalError() }
}
public enum UIKeyboardType: Int, Sendable { case `default`, asciiCapable, numbersAndPunctuation, URL, numberPad, phonePad, namePhonePad, emailAddress, decimalPad, twitter, webSearch, asciiCapableNumberPad }
public struct UITextContentType: Hashable, Sendable {
    public static let name = UITextContentType(), givenName = UITextContentType(), emailAddress = UITextContentType(), oneTimeCode = UITextContentType()
}
extension NSAttributedString.Key {
    public static var font: NSAttributedString.Key { fatalError() }
    public static var foregroundColor: NSAttributedString.Key { fatalError() }
}
@MainActor open class UIBarAppearance: NSObject {
    public override init() { fatalError() }
    open func configureWithDefaultBackground() { fatalError() }
    open func configureWithOpaqueBackground() { fatalError() }
    open func configureWithTransparentBackground() { fatalError() }
    open var backgroundColor: UIColor? { get { fatalError() } set {} }
    open var shadowColor: UIColor? { get { fatalError() } set {} }
}
@MainActor open class UINavigationBarAppearance: UIBarAppearance {
    open var titleTextAttributes: [NSAttributedString.Key: Any] { get { fatalError() } set {} }
    open var largeTitleTextAttributes: [NSAttributedString.Key: Any] { get { fatalError() } set {} }
}
@MainActor open class UITabBarAppearance: UIBarAppearance {}
@MainActor open class UIView: NSObject {}
@MainActor open class UIViewController: NSObject {}
@MainActor open class UINavigationBar: UIView {
    public static func appearance() -> UINavigationBar { fatalError() }
    open var standardAppearance: UINavigationBarAppearance { get { fatalError() } set {} }
    open var compactAppearance: UINavigationBarAppearance? { get { fatalError() } set {} }
    open var scrollEdgeAppearance: UINavigationBarAppearance? { get { fatalError() } set {} }
}
@MainActor open class UIActivity: NSObject { public struct ActivityType: Hashable, Sendable {} }
@MainActor open class UIActivityViewController: UIViewController {
    public init(activityItems: [Any], applicationActivities: [UIActivity]?) { fatalError() }
}
#endif
