// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "AlarmCore",
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [
        .library(name: "AlarmCore", targets: ["AlarmCore"])
    ],
    targets: [
        .target(name: "AlarmCore"),
        .testTarget(name: "AlarmCoreTests", dependencies: ["AlarmCore"])
    ]
)
