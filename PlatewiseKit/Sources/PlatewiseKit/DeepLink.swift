import Foundation

/// platewise:// links from the widgets. A link only says where to go; it never starts, changes or deletes anything.
public enum DeepLink: Equatable, Sendable {
    case today, workout, routine(String)

    public init?(_ url: URL) {
        guard url.scheme?.lowercased() == "platewise", url.user == nil, url.password == nil, url.port == nil, url.query == nil, url.fragment == nil else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }
        switch (url.host, parts.count) {
        case ("today", 0): self = .today
        case ("workout", 0): self = .workout
        case ("routine", 1) where DeepLink.valid(parts[0]): self = .routine(parts[0])
        default: return nil
        }
    }
    public var url: URL {
        let path = switch self { case .today: "today"; case .workout: "workout"; case .routine(let id): "routine/" + id }
        return URL(string: "platewise://" + path) ?? URL(string: "platewise://today")!
    }
    private static func valid(_ id: String) -> Bool { !id.isEmpty && id.count <= 64 && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") } }
}
