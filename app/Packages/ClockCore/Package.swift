// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ClockCore",
    defaultLocalization: "en",
    platforms: [.iOS(.v15), .macOS(.v15), .watchOS(.v11)],
    products: [
        .library(name: "ClockCore", targets: ["ClockCore"]),
        .library(name: "DialKit", targets: ["DialKit"]),
    ],
    targets: [
        .target(
            name: "CAstronomy",
            path: "Sources/CAstronomy",
            exclude: ["LICENSE-AstronomyEngine.txt"],
            cSettings: [.unsafeFlags(["-w"])]
        ),
        .target(name: "ClockCore", dependencies: ["CAstronomy"]),
        .target(name: "DialKit", dependencies: ["ClockCore"]),
        .testTarget(name: "ClockCoreTests", dependencies: ["ClockCore"]),
        .testTarget(name: "DialKitTests", dependencies: ["DialKit", "ClockCore"]),
    ]
)


