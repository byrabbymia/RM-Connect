// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RMConnect",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "RMConnectCore", targets: ["RMConnectCore"]),
        .executable(name: "RMConnect", targets: ["RMConnect"])
    ],
    targets: [
        .target(
            name: "RMConnectCore",
            path: "Sources/RMConnectCore"
        ),
        .executableTarget(
            name: "RMConnect",
            dependencies: ["RMConnectCore"],
            path: "Sources/RMConnect",
            exclude: ["Resources"]
        ),
        .testTarget(
            name: "RMConnectTests",
            dependencies: ["RMConnectCore"],
            path: "Tests/RMConnectTests"
        )
    ]
)
