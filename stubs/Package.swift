// swift-tools-version: 5.10
// Type-check-only stand-ins for Apple frameworks. tools/check.sh compiles these directly with swiftc
// (same order and flags); this manifest is for `swift build` / editor use. Add -Xswiftc -DWATCH_STUB for watch.
import PackageDescription

let deps: [(String, [String])] = [
    ("FoundationShim", []), ("CoreGraphics", ["FoundationShim"]), ("UniformTypeIdentifiers", []),
    ("UIKit", ["CoreGraphics"]), ("AppIntents", ["FoundationShim"]),
    ("SwiftUI", ["CoreGraphics", "UIKit", "UniformTypeIdentifiers", "AppIntents"]), ("Charts", ["SwiftUI"]),
    ("HealthKit", []), ("ActivityKit", ["FoundationShim"]), ("WidgetKit", ["SwiftUI", "ActivityKit"]),
    ("WatchKit", ["SwiftUI", "HealthKit", "UIKit"]), ("WatchConnectivity", []), ("UserNotifications", []),
    ("AVFoundation", []), ("AudioToolbox", []),
]
let package = Package(
    name: "AppleStubs",
    products: deps.map { .library(name: $0.0, targets: [$0.0]) },
    targets: deps.map { .target(name: $0.0, dependencies: $0.1.map { .byName(name: $0) }) }
)
