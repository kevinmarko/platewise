import Foundation
import UniformTypeIdentifiers

public struct SafeAreaRegions: OptionSet, Sendable { public var rawValue: UInt; public init(rawValue: UInt) { fatalError() }; public static var all: Self { fatalError() }; public static var container: Self { fatalError() }; public static var keyboard: Self { fatalError() } }
public struct ContentShapeKinds: OptionSet, Sendable { public var rawValue: Int; public init(rawValue: Int) { fatalError() }; public static var interaction: Self { fatalError() }; public static var dragPreview: Self { fatalError() }; public static var accessibility: Self { fatalError() } }
public struct ContainerBackgroundPlacement: Sendable {
    #if WATCH_STUB
    public static var tabView: ContainerBackgroundPlacement { fatalError() }
    public static var navigation: ContainerBackgroundPlacement { fatalError() }
    #endif
    public init() {}
}
public protocol TextSelectability { static var allowsSelection: Bool { get } }
public struct EnabledTextSelectability: TextSelectability { public static var allowsSelection: Bool { true } }
public struct DisabledTextSelectability: TextSelectability { public static var allowsSelection: Bool { false } }
extension TextSelectability where Self == EnabledTextSelectability { public static var enabled: EnabledTextSelectability { fatalError() } }
extension TextSelectability where Self == DisabledTextSelectability { public static var disabled: DisabledTextSelectability { fatalError() } }
public enum Prominence: Sendable { case standard, increased }
public struct MatchedGeometryProperties: OptionSet, Sendable { public var rawValue: UInt32; public init(rawValue: UInt32) { fatalError() }; public static var position: Self { fatalError() }; public static var size: Self { fatalError() }; public static var frame: Self { fatalError() } }
public struct PlaceholderContentView<Value>: View { public typealias Body = Never }
public struct ButtonRepeatBehavior: Hashable, Sendable { public static var automatic: Self { fatalError() }; public static var enabled: Self { fatalError() }; public static var disabled: Self { fatalError() } }
public struct ListSectionSpacing: Sendable { public static var `default`: Self { fatalError() }; public static var compact: Self { fatalError() }; public static func custom(_ spacing: CGFloat) -> Self { fatalError() } }
public struct AccessibilityTraits: SetAlgebra, Sendable {
    public typealias Element = AccessibilityTraits
    public init() {}
    public func contains(_ member: Self) -> Bool { fatalError() }
    public func union(_ other: Self) -> Self { fatalError() }
    public func intersection(_ other: Self) -> Self { fatalError() }
    public func symmetricDifference(_ other: Self) -> Self { fatalError() }
    public mutating func insert(_ newMember: Self) -> (inserted: Bool, memberAfterInsert: Self) { fatalError() }
    public mutating func remove(_ member: Self) -> Self? { fatalError() }
    public mutating func update(with newMember: Self) -> Self? { fatalError() }
    public mutating func formUnion(_ other: Self) { fatalError() }
    public mutating func formIntersection(_ other: Self) { fatalError() }
    public mutating func formSymmetricDifference(_ other: Self) { fatalError() }
    public static func == (l: Self, r: Self) -> Bool { fatalError() }
    public static var isButton: Self { fatalError() }
    public static var isHeader: Self { fatalError() }
    public static var isSelected: Self { fatalError() }
    public static var isLink: Self { fatalError() }
    public static var isSearchField: Self { fatalError() }
    public static var isImage: Self { fatalError() }
    public static var playsSound: Self { fatalError() }
    public static var isKeyboardKey: Self { fatalError() }
    public static var isStaticText: Self { fatalError() }
    public static var isSummaryElement: Self { fatalError() }
    public static var updatesFrequently: Self { fatalError() }
    public static var startsMediaSession: Self { fatalError() }
    public static var allowsDirectInteraction: Self { fatalError() }
    public static var causesPageTurn: Self { fatalError() }
    public static var isModal: Self { fatalError() }
    public static var isToggle: Self { fatalError() }
}
public struct AccessibilityChildBehavior: Hashable, Sendable { public static var ignore: Self { fatalError() }; public static var contain: Self { fatalError() }; public static var combine: Self { fatalError() } }
public struct AccessibilityActionKind: Equatable, Sendable { public static var `default`: Self { fatalError() }; public static var escape: Self { fatalError() }; public static var magicTap: Self { fatalError() } }
public enum AccessibilityAdjustmentDirection: Sendable { case increment, decrement }
public enum AccessibilityHeadingLevel: UInt, Sendable { case unspecified, h1, h2, h3, h4, h5, h6 }
public enum AccessibilityNotification {
    public struct Announcement { public init(_ announcement: String) { fatalError() }; public func post() { fatalError() } }
    public struct LayoutChanged { public init(_ element: Any? = nil) { fatalError() }; public func post() { fatalError() } }
    public struct ScreenChanged { public init(_ element: Any? = nil) { fatalError() }; public func post() { fatalError() } }
}
#if !WATCH_STUB
public protocol MenuStyle {}
public struct DefaultMenuStyle: MenuStyle { public init() {} }
public struct ButtonMenuStyle: MenuStyle { public init() {} }
extension MenuStyle where Self == DefaultMenuStyle { public static var automatic: DefaultMenuStyle { fatalError() } }
extension MenuStyle where Self == ButtonMenuStyle { public static var button: ButtonMenuStyle { fatalError() } }
public struct MenuOrder: Hashable, Sendable { public static var automatic: Self { fatalError() }; public static var priority: Self { fatalError() }; public static var fixed: Self { fatalError() } }
public struct MenuActionDismissBehavior: Equatable, Sendable { public static var automatic: Self { fatalError() }; public static var enabled: Self { fatalError() }; public static var disabled: Self { fatalError() } }
public struct PageIndexViewStyle: Sendable {
    public struct BackgroundDisplayMode: Sendable { public static var automatic: Self { fatalError() }; public static var always: Self { fatalError() }; public static var never: Self { fatalError() } }
    public static var page: PageIndexViewStyle { fatalError() }
    public static func page(backgroundDisplayMode: BackgroundDisplayMode) -> PageIndexViewStyle { fatalError() }
}
public struct HoverEffect: Sendable { public static var automatic: Self { fatalError() }; public static var highlight: Self { fatalError() }; public static var lift: Self { fatalError() } }
public struct KeyEquivalent: Sendable, ExpressibleByExtendedGraphemeClusterLiteral { public init(extendedGraphemeClusterLiteral: Character) { fatalError() }; public static var `return`: Self { fatalError() }; public static var escape: Self { fatalError() } }
public struct EventModifiers: OptionSet, Sendable { public var rawValue: Int; public init(rawValue: Int) { fatalError() }; public static var command: Self { fatalError() }; public static var shift: Self { fatalError() } }
public struct EditButton: View { public typealias Body = Never; public init() { fatalError() } }
public struct PasteButton: View { public typealias Body = Never; public init<T: Transferable>(payloadType: T.Type, onPaste: @escaping ([T]) -> Void) { fatalError() } }
#else
public enum DigitalCrownRotationalSensitivity: Sendable { case low, medium, high }
public struct DigitalCrownEvent: Sendable { public var offset: Double; public var velocity: Double }
#endif
