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

public struct IntentDialog: ExpressibleByStringLiteral, ExpressibleByStringInterpolation, Sendable {
    public init(stringLiteral value: String) { fatalError() }
    public init(_ descriptionText: LocalizedStringResource) { fatalError() }
}
extension IntentResultContainer: ProvidesDialog where Dialog == IntentDialog {}
extension IntentResult where Self == IntentResultContainer<Never, Never, Never, IntentDialog> {
    public static func result(dialog: IntentDialog) -> Self { fatalError() }
}

public struct TypeDisplayRepresentation: ExpressibleByStringLiteral, ExpressibleByStringInterpolation, Sendable {
    public init(stringLiteral value: String) { fatalError() }
}
public struct DisplayRepresentation: ExpressibleByStringLiteral, ExpressibleByStringInterpolation, Sendable {
    public init(stringLiteral value: String) { fatalError() }
    public init(title: LocalizedStringResource, subtitle: LocalizedStringResource? = nil) { fatalError() }
}
public protocol AppEntity: _IntentValue, Identifiable where ID: Sendable {
    associatedtype DefaultQuery: EntityQuery where DefaultQuery.Entity == Self
    static var defaultQuery: DefaultQuery { get }
    static var typeDisplayRepresentation: TypeDisplayRepresentation { get }
    var displayRepresentation: DisplayRepresentation { get }
}
public protocol EntityQuery: Sendable {
    associatedtype Entity: AppEntity
    associatedtype Result: Collection = [Entity] where Result.Element == Entity
    init()
    func entities(for identifiers: [Entity.ID]) async throws -> [Entity]
    func suggestedEntities() async throws -> Result
}
public protocol EntityStringQuery: EntityQuery {
    func entities(matching string: String) async throws -> Result
}

public struct AppShortcutPhraseToken: Sendable { public static var applicationName: AppShortcutPhraseToken { fatalError() } }
public struct AppShortcutPhrase<Intent: AppIntent>: ExpressibleByStringInterpolation {
    public init(stringLiteral value: String) { fatalError() }
    public init(stringInterpolation: StringInterpolation) { fatalError() }
    public struct StringInterpolation: StringInterpolationProtocol {
        public init(literalCapacity: Int, interpolationCount: Int) {}
        public mutating func appendLiteral(_ literal: String) {}
        public mutating func appendInterpolation(_ token: AppShortcutPhraseToken) {}
        public mutating func appendInterpolation<Value: _IntentValue>(_ keyPath: KeyPath<Intent, IntentParameter<Value>>) {}
    }
}
public struct AppShortcut {
    public init<Intent: AppIntent>(intent: Intent, phrases: [AppShortcutPhrase<Intent>], shortTitle: LocalizedStringResource, systemImageName: String) { fatalError() }
}
@resultBuilder public struct AppShortcutsBuilder {
    public static func buildBlock(_ components: AppShortcut...) -> [AppShortcut] { components }
}
public protocol AppShortcutsProvider {
    @AppShortcutsBuilder static var appShortcuts: [AppShortcut] { get }
}
extension AppShortcutsProvider { public static func updateAppShortcutParameters() { fatalError() } }
