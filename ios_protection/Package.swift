// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "IosProtectionCore",
    platforms: [
        .iOS(.v15),
        .macOS(.v12),
    ],
    products: [
        .library(
            name: "IosProtectionCore",
            targets: ["IosProtectionCore"]
        ),
    ],
    targets: [
        .target(
            name: "IosProtectionCore",
            path: "Sources/IosProtectionCore"
        ),
        .testTarget(
            name: "IosProtectionCoreTests",
            dependencies: ["IosProtectionCore"],
            path: "Tests/IosProtectionCoreTests"
        ),
    ]
)
