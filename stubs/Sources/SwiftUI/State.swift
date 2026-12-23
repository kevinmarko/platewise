import Foundation
import Observation

public protocol DynamicProperty { mutating func update() }
extension DynamicProperty { public mutating func update() {} }

@propertyWrapper public struct State<Value>: DynamicProperty {
    public init(wrappedValue value: Value) { fatalError() }
    public init(initialValue value: Value) { fatalError() }
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: Binding<Value> { fatalError() }
}
extension State where Value: ExpressibleByNilLiteral { public init() { fatalError() } }
extension State: Sendable where Value: Sendable {}

@propertyWrapper @dynamicMemberLookup public struct Binding<Value>: DynamicProperty, @unchecked Sendable {
    @preconcurrency public init(get: @escaping @isolated(any) @Sendable () -> Value, set: @escaping @isolated(any) @Sendable (Value) -> Void) { fatalError() }
    @preconcurrency public init(get: @escaping @isolated(any) @Sendable () -> Value, set: @escaping @isolated(any) @Sendable (Value, Transaction) -> Void) { fatalError() }
    public static func constant(_ value: Value) -> Binding<Value> { fatalError() }
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: Binding<Value> { fatalError() }
    public init(projectedValue: Binding<Value>) { fatalError() }
    public subscript<Subject>(dynamicMember keyPath: WritableKeyPath<Value, Subject>) -> Binding<Subject> { fatalError() }
    public init<V>(_ base: Binding<V>) where Value == V? { fatalError() }
    public init?(_ base: Binding<Value?>) { fatalError() }
    public func animation(_ animation: Animation? = .default) -> Binding<Value> { fatalError() }
    public func transaction(_ transaction: Transaction) -> Binding<Value> { fatalError() }
}
extension Binding: Identifiable where Value: Identifiable { public var id: Value.ID { fatalError() } }
extension Binding: Sequence where Value: MutableCollection {
    public typealias Element = Binding<Value.Element>
    public typealias Iterator = IndexingIterator<Binding<Value>>
}
extension Binding: Collection where Value: MutableCollection {
    public typealias Index = Value.Index
    public var startIndex: Value.Index { fatalError() }
    public var endIndex: Value.Index { fatalError() }
    public func index(after i: Value.Index) -> Value.Index { fatalError() }
    public subscript(position: Value.Index) -> Binding<Value.Element> { fatalError() }
}
extension Binding: BidirectionalCollection where Value: BidirectionalCollection & MutableCollection { public func index(before i: Value.Index) -> Value.Index { fatalError() } }
extension Binding: RandomAccessCollection where Value: RandomAccessCollection & MutableCollection {}

@propertyWrapper @dynamicMemberLookup public struct Bindable<Value> {
    public init(_never: Never) { fatalError() }
    public var wrappedValue: Value { get { fatalError() } set {} }
    public var projectedValue: Bindable<Value> { fatalError() }
}
extension Bindable where Value: AnyObject & Observable {
    public init(_ wrappedValue: Value) { fatalError() }
    public init(wrappedValue: Value) { fatalError() }
    public init(projectedValue: Bindable<Value>) { fatalError() }
    public subscript<Subject>(dynamicMember keyPath: ReferenceWritableKeyPath<Value, Subject>) -> Binding<Subject> { fatalError() }
}

@propertyWrapper public struct Environment<Value>: DynamicProperty {
    public init(_ keyPath: KeyPath<EnvironmentValues, Value>) { fatalError() }
    public var wrappedValue: Value { fatalError() }
}
extension Environment {
    public init(_ objectType: Value.Type) where Value: AnyObject & Observable { fatalError() }
    public init<T: AnyObject & Observable>(_ objectType: T.Type) where Value == T? { fatalError() }
}

public protocol EnvironmentKey { associatedtype Value; static var defaultValue: Value { get } }

public enum ScenePhase: Comparable, Hashable, Sendable { case background, inactive, active }
public enum ColorScheme: CaseIterable, Hashable, Sendable { case light, dark }
public enum ColorSchemeContrast: Hashable, Sendable { case standard, increased }
public enum UserInterfaceSizeClass: Hashable, Sendable { case compact, regular }
public enum LayoutDirection: Hashable, Sendable { case leftToRight, rightToLeft }
public enum DynamicTypeSize: Hashable, Comparable, CaseIterable, Sendable {
    case xSmall, small, medium, large, xLarge, xxLarge, xxxLarge, accessibility1, accessibility2, accessibility3, accessibility4, accessibility5
    public var isAccessibilitySize: Bool { fatalError() }
}
@MainActor @preconcurrency public struct DismissAction { public func callAsFunction() { fatalError() } }
@MainActor @preconcurrency public struct DismissSearchAction { public func callAsFunction() { fatalError() } }
@MainActor @preconcurrency public struct OpenURLAction {
    public struct Result: Sendable { public static var handled: Result { fatalError() }; public static var discarded: Result { fatalError() }; public static var systemAction: Result { fatalError() } }
    public init(handler: @escaping (URL) -> Result) { fatalError() }
    public func callAsFunction(_ url: URL) { fatalError() }
}
@MainActor @preconcurrency public struct RefreshAction { public func callAsFunction() async { fatalError() } }

public struct EnvironmentValues {
    public init() { fatalError() }
    public subscript<K: EnvironmentKey>(key: K.Type) -> K.Value { get { fatalError() } set {} }
    public var scenePhase: ScenePhase { get { fatalError() } set {} }
    public var colorScheme: ColorScheme { get { fatalError() } set {} }
    public var colorSchemeContrast: ColorSchemeContrast { fatalError() }
    public var dynamicTypeSize: DynamicTypeSize { get { fatalError() } set {} }
    public var dismiss: DismissAction { fatalError() }
    public var isPresented: Bool { fatalError() }
    public var openURL: OpenURLAction { get { fatalError() } set {} }
    public var refresh: RefreshAction? { fatalError() }
    public var locale: Locale { get { fatalError() } set {} }
    public var calendar: Calendar { get { fatalError() } set {} }
    public var timeZone: TimeZone { get { fatalError() } set {} }
    public var displayScale: CGFloat { get { fatalError() } set {} }
    public var pixelLength: CGFloat { fatalError() }
    public var isEnabled: Bool { get { fatalError() } set {} }
    public var font: Font? { get { fatalError() } set {} }
    public var lineLimit: Int? { get { fatalError() } set {} }
    public var layoutDirection: LayoutDirection { get { fatalError() } set {} }
    public var accessibilityReduceMotion: Bool { fatalError() }
    public var accessibilityReduceTransparency: Bool { fatalError() }
    public var accessibilityDifferentiateWithoutColor: Bool { fatalError() }
    public var accessibilityVoiceOverEnabled: Bool { fatalError() }
    public var legibilityWeight: LegibilityWeight? { get { fatalError() } set {} }
    public var isSearching: Bool { fatalError() }
    public var dismissSearch: DismissSearchAction { fatalError() }
    public var redactionReasons: RedactionReasons { get { fatalError() } set {} }
    public var isLuminanceReduced: Bool { get { fatalError() } set {} }
    public var verticalSizeClass: UserInterfaceSizeClass? { get { fatalError() } set {} }
    public var horizontalSizeClass: UserInterfaceSizeClass? { get { fatalError() } set {} }
    #if !WATCH_STUB
    public var editMode: Binding<EditMode>? { get { fatalError() } set {} }
    #endif
}
public enum LegibilityWeight: Hashable, Sendable { case regular, bold }
public struct RedactionReasons: OptionSet, Sendable {
    public var rawValue: Int; public init(rawValue: Int) { fatalError() }
    public static var placeholder: RedactionReasons { fatalError() }
    public static var privacy: RedactionReasons { fatalError() }
    public static var invalidated: RedactionReasons { fatalError() }
}
#if !WATCH_STUB
public enum EditMode: Sendable, Equatable { case inactive, transient, active; public var isEditing: Bool { fatalError() } }
#endif

@propertyWrapper public struct FocusState<Value: Hashable>: DynamicProperty {
    @propertyWrapper public struct Binding {
        public init(_never: Never) { fatalError() }
        public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
        public var projectedValue: FocusState<Value>.Binding { fatalError() }
    }
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: FocusState<Value>.Binding { fatalError() }
    public init() where Value == Bool { fatalError() }
    public init<T: Hashable>() where Value == T? { fatalError() }
}

@propertyWrapper public struct AppStorage<Value>: DynamicProperty {
    public init(_never: Never) { fatalError() }
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: Binding<Value> { fatalError() }
}
extension AppStorage {
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Bool { fatalError() }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Int { fatalError() }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Double { fatalError() }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == String { fatalError() }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == URL { fatalError() }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value == Data { fatalError() }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value: RawRepresentable, Value.RawValue == Int { fatalError() }
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value: RawRepresentable, Value.RawValue == String { fatalError() }
}
extension AppStorage where Value: ExpressibleByNilLiteral {
    public init(_ key: String, store: UserDefaults? = nil) where Value == Bool? { fatalError() }
    public init(_ key: String, store: UserDefaults? = nil) where Value == Int? { fatalError() }
    public init(_ key: String, store: UserDefaults? = nil) where Value == Double? { fatalError() }
    public init(_ key: String, store: UserDefaults? = nil) where Value == String? { fatalError() }
    public init(_ key: String, store: UserDefaults? = nil) where Value == URL? { fatalError() }
    public init(_ key: String, store: UserDefaults? = nil) where Value == Data? { fatalError() }
}
@propertyWrapper public struct SceneStorage<Value>: DynamicProperty {
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: Binding<Value> { fatalError() }
    public init(wrappedValue: Value, _ key: String) where Value == Bool { fatalError() }
    public init(wrappedValue: Value, _ key: String) where Value == Int { fatalError() }
    public init(wrappedValue: Value, _ key: String) where Value == String { fatalError() }
    public init(wrappedValue: Value, _ key: String) where Value: RawRepresentable, Value.RawValue == String { fatalError() }
}
@propertyWrapper public struct Namespace: DynamicProperty {
    public init() { fatalError() }
    public var wrappedValue: Namespace.ID { fatalError() }
    public struct ID: Hashable, Sendable {}
}
@propertyWrapper public struct ScaledMetric<Value: BinaryFloatingPoint>: DynamicProperty {
    public var wrappedValue: Value { fatalError() }
    public init(wrappedValue: Value) { fatalError() }
    public init(wrappedValue: Value, relativeTo textStyle: Font.TextStyle) { fatalError() }
}
@propertyWrapper public struct GestureState<Value>: DynamicProperty {
    public init(wrappedValue: Value) { fatalError() }
    public init(initialValue: Value) { fatalError() }
    public var wrappedValue: Value { fatalError() }
    public var projectedValue: GestureState<Value> { fatalError() }
}
public struct Transaction: Sendable {
    public init() { fatalError() }
    public init(animation: Animation?) { fatalError() }
    public var animation: Animation? { get { fatalError() } set {} }
    public var disablesAnimations: Bool { get { fatalError() } set {} }
}
public protocol PreferenceKey { associatedtype Value; static var defaultValue: Value { get }; static func reduce(value: inout Value, nextValue: () -> Value) }
extension PreferenceKey where Value: ExpressibleByNilLiteral { public static var defaultValue: Value { nil } }
