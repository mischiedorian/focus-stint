// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Maccydoro",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "MaccydoroCore"),
        .executableTarget(name: "Maccydoro", dependencies: ["MaccydoroCore"]),
        .testTarget(name: "MaccydoroCoreTests", dependencies: ["MaccydoroCore"]),
    ]
)
