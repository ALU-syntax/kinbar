// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Kinbar",
    defaultLocalization: "en",
    platforms: [.macOS(.v11)],
    products: [
        .executable(name: "Kinbar", targets: ["Kinbar"]),
        .library(name: "KinbarCore", targets: ["KinbarCore"]),
    ],
    targets: [
        // Pure logic: session model, hook/registry readers, status merge. No AppKit.
        .target(name: "KinbarCore"),
        // The menu bar + Touch Bar app.
        .executableTarget(name: "Kinbar", dependencies: ["KinbarCore"]),
        .testTarget(name: "KinbarCoreTests", dependencies: ["KinbarCore"], resources: [.copy("Fixtures")]),
    ]
)
