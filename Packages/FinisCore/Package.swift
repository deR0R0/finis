// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "FinisCore",
    platforms: [.macOS("26.0")],
    products: [
        .library(name: "FinisCore", targets: ["FinisCore"])
    ],
    targets: [
        .target(name: "FinisCore"),
        .testTarget(name: "FinisCoreTests", dependencies: ["FinisCore"])
    ],
    swiftLanguageModes: [.v6]
)
