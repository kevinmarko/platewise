// Only what App/Screens/DescribeRoutine.swift uses. Apple: iOS 26.0.
public final class SystemLanguageModel: Sendable {
    public static var `default`: SystemLanguageModel { fatalError() }
    public enum Availability: Equatable, Sendable {
        public enum UnavailableReason: Equatable, Sendable { case deviceNotEligible, appleIntelligenceNotEnabled, modelNotReady }
        case available
        case unavailable(UnavailableReason)
    }
    public var availability: Availability { fatalError() }
}
public final class LanguageModelSession: @unchecked Sendable {
    public struct Response<Content> { public let content: Content }
    public init(instructions: String? = nil) { fatalError() }
    public func respond(to prompt: String) async throws -> Response<String> { fatalError() }
}
