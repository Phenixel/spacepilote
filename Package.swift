// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "spacepilote",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "spacepilote", targets: ["SpacePilote"])
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.3.0")
    ],
    targets: [
        .executableTarget(
            name: "SpacePilote",
            dependencies: [
                .product(name: "ArgumentParser", package: "swift-argument-parser")
            ]
        ),
        .testTarget(
            name: "SpacePiloteTests",
            dependencies: ["SpacePilote"]
        )
    ]
)
