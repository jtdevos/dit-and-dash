// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MorseTree",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "MorseTree", targets: ["MorseTree"])
    ],
    targets: [
        .executableTarget(
            name: "MorseTree",
            path: "Sources/MorseTree"
        ),
        .testTarget(
            name: "MorseTreeTests",
            dependencies: ["MorseTree"],
            path: "Tests/MorseTreeTests"
        )
    ]
)
