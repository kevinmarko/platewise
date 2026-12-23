// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "PlatewiseKit",
    platforms: [.iOS(.v17), .watchOS(.v10), .macOS(.v14)],
    products: [.library(name: "PlatewiseKit", targets: ["PlatewiseKit"])],
    targets: [
        .target(name: "PlatewiseKit", resources: [.process("Resources")]),
        .testTarget(name: "PlatewiseKitTests", dependencies: ["PlatewiseKit"], resources: [.copy("Goldens")]),
    ]
)
