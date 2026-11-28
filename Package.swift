// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Aright",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ArightCore", targets: ["ArightCore"])
    ],
    targets: [
        .target(name: "ArightCore"),
        .testTarget(name: "ArightCoreTests", dependencies: ["ArightCore"]),
    ]
)
