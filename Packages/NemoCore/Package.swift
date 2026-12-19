// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NemoCore",
    platforms: [.iOS(.v18), .macOS(.v14)],
    products: [
        .library(name: "NemoCore", targets: ["NemoCore"]),
    ],
    targets: [
        .target(name: "NemoCore"),
        .testTarget(name: "NemoCoreTests", dependencies: ["NemoCore"]),
    ],
    swiftLanguageModes: [.v6]
)
