// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "HangWatch",
    platforms: [
        .iOS(.v16),
        .macOS(.v13)
    ],
    products: [
        .library(name: "HangWatch", targets: ["HangWatch"])
    ],
    targets: [
        .target(name: "HangWatch"),
        .testTarget(name: "HangWatchTests", dependencies: ["HangWatch"])
    ]
)
