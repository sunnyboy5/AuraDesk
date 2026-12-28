// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AuraDesk",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "AuraDesk", targets: ["AuraDesk"]),
        .library(name: "AuraDeskCore", targets: ["AuraDeskCore"])
    ],
    targets: [
        .target(
            name: "AuraDeskCore",
            path: "Sources/AuraDeskCore"
        ),
        .executableTarget(
            name: "AuraDesk",
            dependencies: ["AuraDeskCore"],
            path: "Sources/AuraDesk"
        ),
        .testTarget(
            name: "AuraDeskCoreTests",
            dependencies: ["AuraDeskCore"],
            path: "Tests/AuraDeskCoreTests"
        )
    ]
)