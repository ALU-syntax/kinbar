// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Kinbar",
    defaultLocalization: "en",
    platforms: [.macOS(.v11)],
    products: [
        .executable(name: "Kinbar", targets: ["Kinbar"]),
        .library(name: "KinbarCore", targets: ["KinbarCore"]),
        .library(name: "KinbarPets", targets: ["KinbarPets"]),
    ],
    targets: [
        // Pure logic: session model, hook/registry readers, status merge. No AppKit.
        .target(name: "KinbarCore"),
        // Data-driven pixel pet engine; pets live in Resources/pets/*.json.
        .target(name: "KinbarPets", dependencies: ["KinbarCore"], resources: [.copy("Resources/pets")]),
        // The menu bar + Touch Bar app.
        .executableTarget(name: "Kinbar", dependencies: ["KinbarCore", "KinbarPets"], resources: [.process("Resources")]),
        // Renders sprite sheet PNGs for previews: `swift run kinbar-sprites`.
        .executableTarget(name: "kinbar-sprites", dependencies: ["KinbarCore", "KinbarPets"]),
        .testTarget(name: "KinbarCoreTests", dependencies: ["KinbarCore"], resources: [.copy("Fixtures")]),
        .testTarget(name: "KinbarPetsTests", dependencies: ["KinbarPets"]),
    ]
)
