// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MicMute",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "MicMute", targets: ["MicMute"]),
        .executable(name: "MicMuteTests", targets: ["MicMuteTests"]),
    ],
    targets: [
        // Decision logic lives here so it can be unit-tested in isolation.
        .target(name: "MicMuteCore"),
        // Thin AppKit shell: menu bar, windows, app bootstrap.
        .executableTarget(name: "MicMute", dependencies: ["MicMuteCore"]),
        // Dependency-free test harness — runs with Command Line Tools alone
        // (no Xcode/XCTest required): `swift run MicMuteTests`.
        .executableTarget(name: "MicMuteTests", dependencies: ["MicMuteCore"]),
        // XCTest suite for anyone with full Xcode: `swift test`.
        .testTarget(name: "MicMuteCoreTests", dependencies: ["MicMuteCore"]),
    ]
)
