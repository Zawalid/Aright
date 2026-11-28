// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Aright",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ArightCore", targets: ["ArightCore"]),
        .library(name: "ArightSystem", targets: ["ArightSystem"]),
    ],
    targets: [
        .target(name: "ArightCore"),
        .target(name: "ArightSystem", dependencies: ["ArightCore"]),
        .testTarget(name: "ArightCoreTests", dependencies: ["ArightCore"]),
        .testTarget(name: "ArightSystemTests", dependencies: ["ArightSystem"]),
    ]
)
