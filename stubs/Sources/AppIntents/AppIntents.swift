@_exported import FoundationShim

public protocol _IntentValue: Sendable {}
extension String: _IntentValue {}
extension Int: _IntentValue {}
extension Double: _IntentValue {}
extension Bool: _IntentValue {}
extension Date: _IntentValue {}
extension URL: _IntentValue {}
extension Optional: _IntentValue where Wrapped: _IntentValue {}
extension Array: _IntentValue where Element: _IntentValue {}

public protocol IntentResult {}
public protocol ReturnsValue<Value> { associatedtype Value }
public protocol ProvidesDialog {}
public struct IntentResultContainer<Value, OpensIntent, SnippetView, Dialog>: IntentResult {}
extension IntentResult where Self == IntentResultContainer<Never, Never, Never, Never> {
    public static func result() -> Self { fatalError() }
}
public struct IntentDescription: ExpressibleByStringLiteral, ExpressibleByStringInterpolation, Sendable {
    public init(stringLiteral value: String) { fatalError() }
    public init(_ descriptionText: LocalizedStringResource, categoryName: LocalizedStringResource? = nil) { fatalError() }
}
public protocol PersistentlyIdentifiable {}
public protocol AppIntent: PersistentlyIdentifiable, _SupportsAppDependencies, Sendable {
    associatedtype PerformResult: IntentResult
    static var title: LocalizedStringResource { get }
    static var description: IntentDescription? { get }
    static var openAppWhenRun: Bool { get }
    static var isDiscoverable: Bool { get }
    init()
    func perform() async throws -> PerformResult
}
public protocol _SupportsAppDependencies {}
extension AppIntent {
    public static var description: IntentDescription? { fatalError() }
    public static var openAppWhenRun: Bool { fatalError() }
    public static var isDiscoverable: Bool { fatalError() }
    public typealias Parameter = IntentParameter
}
public protocol SystemIntent: AppIntent {}
public protocol LiveActivityIntent: SystemIntent {}
public protocol AudioPlaybackIntent: SystemIntent {}

@propertyWrapper public final class IntentParameter<Value: _IntentValue>: @unchecked Sendable {
    public var wrappedValue: Value { get { fatalError() } set {} }
    public var projectedValue: IntentParameter<Value> { fatalError() }
    public init(title: LocalizedStringResource, description: LocalizedStringResource? = nil) { fatalError() }
    public init(title: LocalizedStringResource, description: LocalizedStringResource? = nil, default defaultValue: Value) { fatalError() }
    public init(wrappedValue: Value, title: LocalizedStringResource, description: LocalizedStringResource? = nil) { fatalError() }
}
