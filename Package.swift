// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FocusStint",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "FocusStintCore"),
        .executableTarget(name: "FocusStint", dependencies: ["FocusStintCore"]),
        .testTarget(name: "FocusStintCoreTests", dependencies: ["FocusStintCore"]),
    ]
)
