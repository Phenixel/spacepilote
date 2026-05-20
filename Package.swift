// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "cleanup-dev",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "cleanup-dev", targets: ["CleanupDev"])
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.3.0")
    ],
    targets: [
        .executableTarget(
            name: "CleanupDev",
            dependencies: [
                .product(name: "ArgumentParser", package: "swift-argument-parser")
            ]
        ),
        .testTarget(
            name: "CleanupDevTests",
            dependencies: ["CleanupDev"]
        )
    ]
)
