@_exported import FoundationShim

public protocol ActivityAttributes: Decodable, Encodable {
    associatedtype ContentState: Decodable, Encodable, Hashable
}
public struct ActivityContent<State: Codable & Hashable> {
    public var state: State
    public var staleDate: Date?
    public var relevanceScore: Double
    public init(state: State, staleDate: Date?, relevanceScore: Double = 0.0) { fatalError() }
}
extension ActivityContent: Sendable where State: Sendable {}
public enum ActivityState: Sendable, Codable { case active, ended, dismissed, stale }
public struct ActivityUIDismissalPolicy: Sendable {
    public static var `default`: ActivityUIDismissalPolicy { fatalError() }
    public static var immediate: ActivityUIDismissalPolicy { fatalError() }
    public static func after(_ date: Date) -> ActivityUIDismissalPolicy { fatalError() }
}
public struct PushType: Sendable { public static var token: PushType { fatalError() } }
public struct AlertConfiguration: Sendable {
    public struct AlertSound: Sendable {
        public static var `default`: AlertSound { fatalError() }
        public static func named(_ name: String) -> AlertSound { fatalError() }
    }
    public init(title: LocalizedStringResource, body: LocalizedStringResource, sound: AlertSound) { fatalError() }
}
public struct ActivityAuthorizationError: Error, Sendable {}
public final class ActivityAuthorizationInfo: Sendable {
    public init() { fatalError() }
    public var areActivitiesEnabled: Bool { fatalError() }
    public var frequentPushesEnabled: Bool { fatalError() }
}
public final class Activity<Attributes: ActivityAttributes>: Identifiable, @unchecked Sendable {
    public let id: String = ""
    public var attributes: Attributes { fatalError() }
    public var content: ActivityContent<Attributes.ContentState> { fatalError() }
    public var activityState: ActivityState { fatalError() }
    public static var activities: [Activity<Attributes>] { fatalError() }
    public static func request(attributes: Attributes, content: ActivityContent<Attributes.ContentState>, pushType: PushType? = nil) throws -> Activity<Attributes> { fatalError() }
    public func update(_ content: ActivityContent<Attributes.ContentState>) async { fatalError() }
    public func update(_ content: ActivityContent<Attributes.ContentState>, alertConfiguration: AlertConfiguration?) async { fatalError() }
    public func end(_ content: ActivityContent<Attributes.ContentState>?, dismissalPolicy: ActivityUIDismissalPolicy = .default) async { fatalError() }
    public struct ContentUpdates: AsyncSequence {
        public typealias Element = ActivityContent<Attributes.ContentState>
        public struct AsyncIterator: AsyncIteratorProtocol { public mutating func next() async -> Element? { fatalError() } }
        public func makeAsyncIterator() -> AsyncIterator { fatalError() }
    }
    public var contentUpdates: ContentUpdates { fatalError() }
    public struct ActivityStateUpdates: AsyncSequence {
        public typealias Element = ActivityState
        public struct AsyncIterator: AsyncIteratorProtocol { public mutating func next() async -> ActivityState? { fatalError() } }
        public func makeAsyncIterator() -> AsyncIterator { fatalError() }
    }
    public var activityStateUpdates: ActivityStateUpdates { fatalError() }
}
